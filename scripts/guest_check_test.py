#!/usr/bin/env python3
"""The self-test of scripts/guest_check.py: the parts with no network.

  python3 -I scripts/guest_check_test.py

Each case writes its fixture in a temporary directory: the parser of the
console, the cpio writer, the change of the field emulate, the files of
the release for a host and the pins.
Exit 0 when each case passes, else 1.
"""

import io
import shutil
import sys
import tarfile
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import guest_check as g  # noqa: E402

FAILED = []


def case(name: str, got, want) -> None:
    if got != want:
        FAILED.append(name)
        print(f"FAIL {name}: got {got!r}, want {want!r}")
    else:
        print(f"ok   {name}")


def states(rows: list[str]) -> list[tuple[str, str, str]]:
    return [tuple(r.split("\t")[:3]) for r in rows]


def test_console() -> None:
    log = ("[    1.0] boot\r\n@gc: kernel 7.3.7 riscv64\r\n"
           "@gc user: check: 1 static ELF files\r\n"
           "@gc user: check: no docker command: skip the test in a scratch container\r\n"
           "@gc-end user 0\r\n"
           "@gc root: check: bwrap: bubblewrap 0.13.1\r\n"
           "@gc root: check: bwrap fails a sandbox with exit 1\r\n"
           "@gc-end root 1\r\n")
    case("console: user and root", states(g.console("riscv64", log)),
         [("riscv64", "check", "pass"), ("riscv64", "check", "skip-env"),
          ("riscv64/root", "check", "pass"), ("riscv64/root", "check", "fail")])
    case("console: no end marker", states(g.console("s390x", "@gc user: check: a\n")),
         [("s390x", "check", "fail")])
    case("console: no result", states(g.console("s390x", "Kernel panic\n")),
         [("s390x", "check", "fail")])


def test_cpio(tmp: Path) -> None:
    tar = tmp / "r.tar"
    with tarfile.open(tar, "w") as t:
        for name, kind, data in (("./bin", tarfile.DIRTYPE, b""), ("./bin/busybox", tarfile.REGTYPE, b"BB"),
                                 ("./bin/sh", tarfile.SYMTYPE, b""), ("./etc/hosts", tarfile.REGTYPE, b"old")):
            i = tarfile.TarInfo(name)
            i.type = kind
            i.mode = 0o755
            if kind == tarfile.SYMTYPE:
                i.linkname = "busybox"
            i.size = len(data)
            t.addfile(i, io.BytesIO(data) if data else None)
        i = tarfile.TarInfo("./bin/ash")
        i.type = tarfile.LNKTYPE
        i.linkname = "./bin/busybox"
        t.addfile(i)
    ovl = tmp / "ovl"
    (ovl / "etc").mkdir(parents=True)
    (ovl / "etc" / "hosts").write_bytes(b"new")
    out = tmp / "i.cpio"
    g.cpio(out, tar, ovl)
    data = out.read_bytes()
    names, files, pos = [], {}, 0
    while True:
        h = data[pos:pos + 110]
        f = [int(h[6 + 8 * k:14 + 8 * k], 16) for k in range(13)]
        nsize, size = f[11], f[6]
        name = data[pos + 110:pos + 110 + nsize - 1].decode()
        pos += 110 + nsize
        pos += -pos % 4
        files[name] = (f[1], f[2], data[pos:pos + size])
        pos += size + (-size % 4)
        if name == "TRAILER!!!":
            break
        names.append(name)
    case("cpio: each name once", sorted(names),
         ["bin", "bin/ash", "bin/busybox", "bin/sh", "dev", "dev/console", "etc", "etc/hosts"])
    case("cpio: the overlay wins", files["etc/hosts"][2], b"new")
    case("cpio: a hard link is a copy", files["bin/ash"][2], b"BB")
    case("cpio: a symbolic link", (files["bin/sh"][0] >> 12, files["bin/sh"][2]), (0o12, b"busybox"))
    case("cpio: the owner is root", {v[1] for v in files.values()}, {0})
    case("cpio: /dev/console", files["dev/console"][0], 0o20600)


def test_native(tmp: Path) -> None:
    rec = tmp / "rec"
    (rec / "scripts").mkdir(parents=True)
    src = Path(__file__).resolve().parent / "pkg.py"
    shutil.copy(src, rec / "scripts" / "pkg.py")
    g.native(rec, "riscv64")
    text = (rec / "scripts" / "pkg.py").read_text()
    case("native: riscv64 has no emulate",
         '"riscv64": ("ubuntu-24.04", "linux/riscv64", "riscv64", "riscv64", "")' in text, True)
    case("native: s390x keeps emulate", '"s390x", "s390x", "s390x")' in text, True)
    try:
        g.native(rec, "riscv64")
        case("native: a second change fails", "no error", "Usage")
    except g.Usage:
        case("native: a second change fails", "Usage", "Usage")


def test_classify() -> None:
    sums = "\n".join(f"{'0' * 64}  {n}" for n in (
        "util-linux-2.42.4.3-linux-s390x.tar.gz", "util-linux-2.42.4.3-linux-s390x.linked.txt",
        "util-linux-2.42.4.3-linux-riscv64.tar.gz", "util-linux-2.42.4.tar.xz", "lsblk-s390x-Linux-full",
        "release-index.json", "SHA256SUMS.sigstore.json", "x.attestation.jsonl"))
    case("classify: util-linux on s390x", g.classify(sums, "2.42.4.3", "s390x"),
         ["dist util-linux-2.42.4.3-linux-s390x.tar.gz", "dist util-linux-2.42.4.3-linux-s390x.linked.txt",
          "source util-linux-2.42.4.tar.xz", "meta release-index.json"])
    names = "util-linux-2.42.4-linux-amd64.tar.gz\nutil-linux-2.42.4.tar.xz\nlsblk-x86_64-Linux-full\n"
    case("classify: names, release with no .N", g.classify(names, "2.42.4", "amd64"),
         ["dist util-linux-2.42.4-linux-amd64.tar.gz", "source util-linux-2.42.4.tar.xz"])
    names = ("tailscale-ws-1.106.4-linux-amd64.tar.gz\ntailscale-ws-1.106.4-windows-amd64.zip\n"
             "tailscale-ws-1.106.4-windows-amd64-setup.exe\ntailscale-ws-1.106.4-windows-amd64.linked.txt\n"
             "wintun-0.14.1.zip\n")
    case("classify: the files of windows-amd64 are not source", g.classify(names, "1.106.4", "amd64"),
         ["dist tailscale-ws-1.106.4-linux-amd64.tar.gz", "source wintun-0.14.1.zip"])


def test_pins() -> None:
    for h in g.GUESTS:
        rows = [r.split("\t") for r in g.pins(h)]
        case(f"pins {h}: each SHA-256 has 64 digits",
             all(len(s) == 64 for k, s, _ in rows if k != "image"), True)
        case(f"pins {h}: one image", [k for k, _, _ in rows].count("image"), 1)


def main() -> int:
    with tempfile.TemporaryDirectory() as d:
        test_console()
        test_cpio(Path(d))
        test_native(Path(d))
        test_classify()
        test_pins()
    print(f"guest_check_test: {len(FAILED)} failures")
    return 1 if FAILED else 0


if __name__ == "__main__":
    sys.exit(main())
