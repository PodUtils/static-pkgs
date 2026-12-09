#!/usr/bin/env python3
"""The self-test of scripts/verify_release.py: the parts with no network.

  python3 -I scripts/verify_release_test.py

Each case writes its fixture in a temporary directory: the rule of the
bare assets (scripts/assemble.sh), the states of the lines of a check,
the check of SHA256SUMS and of the digests, the match of binfmt_misc and
the matrix. Exit 0 when each case passes, else 1.
"""

import hashlib
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verify_release as v  # noqa: E402

FAILED = []


def case(name: str, got, want) -> None:
    if got != want:
        FAILED.append(name)
        print(f"FAIL {name}: got {got!r}, want {want!r}")
    else:
        print(f"ok   {name}")


def states(rows: list[str]) -> list[tuple[str, str, str]]:
    return [tuple(r.split("\t")[:3]) for r in rows]


def test_names() -> None:
    case("bare: a plain name", v.bare_ok("jq", ["*"]), True)
    case("bare: + of c++filt", v.bare_ok("c++filt", ["*"]), False)
    case("bare: [ of coreutils", v.bare_ok("[", ["*"]), False)
    case("bare: a leading dot", v.bare_ok(".hidden", ["*"]), False)
    case("bare: a pattern of pkg.toml", v.bare_ok("mount", ["[a-l]*"]), False)
    case("bare: a second pattern", v.bare_ok("mount", ["[a-l]*", "m*"]), True)
    case("tag: one name", v.tag_names("dash-0.5.13.6.1"), [("dash", "0.5.13.6.1")])
    case("tag: a name with a number", v.tag_names("demo-2-1.0"), [("demo-2", "1.0")])


def put(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def test_bare(tmp: Path) -> None:
    d, x = tmp / "assets", tmp / "x"
    toml = {"hosts": ["amd64", "arm64"], "bare": ["*"]}
    for h in ("amd64", "arm64"):
        a = f"demo-1.0-linux-{h}.tar.gz"
        put(d / a, b"archive")
        put(x / a / "bin" / "demo", f"elf {h}".encode())
        put(x / a / "bin" / "c++filt", b"elf")
        put(x / a / "bin" / "run-demo", b"#!/bin/sh\n")  # a script: no bare asset
        os.symlink("demo", x / a / "bin" / "demo-link")
    put(d / "demo-x86_64-Linux-full", b"elf amd64")
    put(d / "demo-aarch64-Linux-full", b"elf arm64")
    case("bare: each member has its asset", states(v.bare(d, x, toml, "1.0")),
         [("amd64", "bare", "pass"), ("arm64", "bare", "pass")])
    put(d / "demo-link-x86_64-Linux-full", b"elf amd64")
    got = v.bare(d, x, toml, "1.0")
    case("bare: a link of the older rule", (states(got)[0], "1 of a link" in got[0]),
         (("amd64", "bare", "pass"), True))
    put(d / "demo-link-x86_64-Linux-full", b"other")
    case("bare: a link with other bytes", states(v.bare(d, x, toml, "1.0"))[0], ("amd64", "bare", "fail"))
    (d / "demo-link-x86_64-Linux-full").unlink()
    put(d / "demo-aarch64-Linux-full", b"other bytes")
    put(d / "old-x86_64-Linux-full", b"elf")
    (d / "demo-x86_64-Linux-full").unlink()
    got = v.bare(d, x, toml, "1.0")
    case("bare: missing, changed and extra", states(got),
         [("arm64", "bare", "fail"), ("amd64", "bare", "fail"), ("amd64", "bare", "fail")])
    case("bare: the changed asset", "demo-aarch64-Linux-full is not ./bin/demo" in got[0], True)
    case("bare: the missing asset", "no bare asset demo-x86_64-Linux-full" in got[1], True)
    case("bare: the extra asset", "old-x86_64-Linux-full is no ./bin member" in got[2], True)
    os.symlink("/etc/hostname", x / "demo-1.0-linux-amd64.tar.gz" / "bin" / "out")
    got = v.bare(d, x, {"hosts": ["amd64"]}, "1.0")
    case("bare: a member leaves the archive", "./bin/out of demo-1.0-linux-amd64.tar.gz leaves" in got[0], True)


SKIPS = """check: 1 members of demo-1.0-linux-armv7.tar.gz
check: rg searches a tree, and skips .gitignore and hidden files
check: qemu-arm runs bwrap on this runner: skip the sandbox
check: no docker: the run in a scratch container is skipped
check: nft -c needs netlink on this host: skip
a line of a tool
check: demo 1.0 linux-armv7: the assets pass
"""


def test_checklog() -> None:
    got = states(v.checklog("armv7", SKIPS, 0))
    case("checklog: pass and skip-env", [s for _, _, s in got],
         ["pass", "pass", "skip-env", "skip-env", "skip-env", "pass"])
    text = "check: demo: demo 1.0\ncheck: demo gives 'x', not 'y'\n"
    got = v.checklog("amd64", text, 1)
    case("checklog: the last line fails", states(got),
         [("amd64", "check", "pass"), ("amd64", "check", "fail")])
    case("checklog: the reason", got[-1].endswith("exit 1: demo gives 'x', not 'y'"), True)
    case("checklog: no line", states(v.checklog("amd64", "", 0)), [("amd64", "check", "pass")])
    case("checklog: exit 124", states(v.checklog("amd64", "", 124)), [("amd64", "check", "fail")])


def test_sums(tmp: Path) -> None:
    d = tmp / "sums"
    put(d / "a.tar.gz", b"a")
    put(d / "b.txt", b"b")
    put(d / "TAG.attestation.jsonl", b"att")
    h = {n: hashlib.sha256((d / n).read_bytes()).hexdigest() for n in ("a.tar.gz", "b.txt")}
    put(d / "SHA256SUMS", f"{h['a.tar.gz']}  a.tar.gz\n{h['b.txt']}  b.txt\n".encode())
    listed = [("a.tar.gz", f"sha256:{h['a.tar.gz']}", 1), ("b.txt", "-", 1),
              ("SHA256SUMS", "-", -1), ("TAG.attestation.jsonl", "-", 3)]
    case("sums: each file", states(v.sums(d, listed)),
         [("release", "sums", "pass"), ("release", "digest", "pass")])
    listed[0] = ("a.tar.gz", "sha256:" + "0" * 64, 1)
    listed.append(("c.txt", "-", 1))
    put(d / "c.txt", b"c")
    put(d / "b.txt", b"B")
    got = states(v.sums(d, listed))
    case("sums: a changed file, a file not listed, a wrong digest", got,
         [("release", "sums", "fail"), ("release", "sums", "fail"), ("release", "digest", "fail")])
    put(d / "SHA256SUMS", f"{h['a.tar.gz']}  g++.txt\n".encode())
    put(d / "g...txt", b"g")
    got = v.sums(d, [("g...txt", "-", 1)])
    case("sums: GitHub renames +", "(GitHub renamed it g...txt)" in got[0], True)


ARM = """enabled
interpreter /usr/local/bin/qemu-arm-static-pkgs
flags: F
offset 0
magic 7f454c4601010100000000000000000002002800
mask ffffffffffffff00fffffffffffffffffeffffff
"""


def test_binfmt() -> None:
    arm = b"\x7fELF\x01\x01\x01\x00" + b"\x00" * 8 + b"\x02\x00\x28\x00"
    aarch64 = b"\x7fELF\x02\x01\x01\x00" + b"\x00" * 8 + b"\x02\x00\xb7\x00"
    case("binfmt: arm matches", v.binfmt_match(arm, ARM), True)
    case("binfmt: aarch64 does not match", v.binfmt_match(aarch64, ARM), False)
    case("binfmt: a disabled entry", v.binfmt_match(arm, ARM.replace("enabled", "disabled")), False)
    case("elf: the machine of aarch64", v.elf_kind(aarch64), (2, 183))
    case("elf: the machine of each host", sorted(set(v.MACHINES) ^ set(v.pkg.HOSTS)), [])


def test_matrix() -> None:
    rows = v.read_results("\n".join([
        "release\tsums\tpass\t3 files", "release\tbundle\tabsent\tno bundle",
        "amd64\tstatic\tpass\t1", "amd64\tcheck\tpass\ta", "amd64\tcheck\tskip-env\tb",
        "arm64\tcheck\tuntested\tno binfmt"]))
    out, rc = v.matrix(rows)
    case("matrix: the release row", out[0],
         "release: sums=pass digest=untested bundle=absent index=untested")
    case("matrix: skip-env over pass", out[2].split()[1:], ["pass", "untested", "skip-env"])
    case("matrix: a fault exits 1", (rc, out[-1]), (1, "  release bundle absent: no bundle"))


def test_freeze() -> None:
    rows = v.read_results("\n".join([
        "release\tsums\tfail\ta changed file", "release\tbundle\tabsent\tno bundle",
        "release\tindex\tabsent\tno index", "amd64\tbare\tfail\tno bare asset",
        "amd64\tstatic\tfail\tnot static", "amd64\tbare\tpass\t0 bare assets"]))
    got = v.read_results("\n".join(v.freeze(rows, "PodUtils/podos")))
    case("freeze: bundle, index and bare", [r[2] for r in got],
         ["fail", "frozen", "frozen", "frozen", "fail", "pass"])
    case("freeze: the reason", got[1][3], "moved to PodUtils/podos: no bundle")
    out, rc = v.matrix(got[1:4])
    case("freeze: no fault", (rc, out[0], out[-1]),
         (0, "release: sums=untested digest=untested bundle=frozen index=frozen", "faults: 0"))


def main() -> int:
    test_names()
    test_checklog()
    test_binfmt()
    test_matrix()
    test_freeze()
    with tempfile.TemporaryDirectory() as t:
        test_bare(Path(t))
        test_sums(Path(t))
    print(f"verify_release_test: {len(FAILED)} failed")
    return 1 if FAILED else 0


if __name__ == "__main__":
    sys.exit(main())
