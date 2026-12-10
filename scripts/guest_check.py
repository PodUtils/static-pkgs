#!/usr/bin/env python3
"""The helper of scripts/guest-check.sh (T-027): the pins of the guest,
the initramfs and the parser of the console. It uses no network.

  python3 -I scripts/guest_check.py host HOST FIELD
  python3 -I scripts/guest_check.py pins HOST
  python3 -I scripts/guest_check.py native RECIPE HOST
  python3 -I scripts/guest_check.py cpio OUT TAR OVERLAY
  python3 -I scripts/guest_check.py console HOST LOG
  python3 -I scripts/guest_check.py classify SUMS RELEASE HOST

host: one field of the guest of HOST: qemu (the name of the system
emulator), args (the words of the machine for qemu), console (the
serial console of the kernel), alpine (the Alpine architecture of the
root file system), kernel (the file of the kernel) and modules (the
modules of the kernel to load, or nothing) and personality (a command
that runs check.sh, or nothing).
pins: one line KIND<TAB>SHA256<TAB>URL for each download of the guest of
HOST. KIND is podos (a file of the signed SHA256SUMS of the podos
release), alpine (a file that Alpine signs; URL.asc is its signature)
or image (the container image that runs apk).
native: set the field emulate of HOST to "" in RECIPE/scripts/pkg.py (a
copy of the recipe at the tag): in the guest the kernel runs the
programs of HOST natively, so a check must not skip as under qemu-user.
cpio: write the initramfs OUT (cpio newc, each owner root) from the
members of the tar file TAR, then the files of the directory OVERLAY. A
file of OVERLAY replaces the member of TAR with the same path. No root is
necessary on the host.
console: read the console LOG of a guest and print the result lines of
scripts/verify_release.py (SCOPE CHECK STATE DETAIL). SCOPE is HOST for
the run as the user check (with sudo, as on a runner) and HOST/root for
the run as root. A run with no end marker fails.
classify: one line KIND NAME for each file of SUMS (SHA256SUMS of the
release RELEASE, or one file name on each line) that a check of HOST
needs (here and in scripts/verify-release.sh): dist (a file
PART-RELEASE-linux-HOST.*), meta (release-index.json) or source (a
source asset). A file of another host (PART-RELEASE-linux-OTHER.*), a
bare asset (PROG-UNAME-Linux-SET), SHA256SUMS* and *.attestation.jsonl
are not needed. A source name can hold "-linux-" (util-linux-2.42.4.tar.xz).

Each command exits 64 on a usage error.
"""
import re
import stat
import sys
import tarfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pkg  # noqa: E402  (scripts/pkg.py: HOSTS)
import verify_release  # noqa: E402  (checklog, line)

# The release of podos with the TCG kernels and the static QEMU system
# emulators for an amd64 host. pod-release of podcrates v0.88.0 verified
# its SHA256SUMS (SHA-256 below) on 2026-12-08, signed by
# https://github.com/PodUtils/podos/.github/workflows/release.yml@refs/heads/main.
PODOS_TAG = "podos-20261205-1ba8863"
PODOS_SUMS = "7b2c0b620435f5f8de28a87b5d03c7b15ef8142f2ce9d03c452cc7984a7263b6"
PODOS = {
    "qemu-system-aarch64-11.1.3-linux-amd64.tar.gz": "39dc93ab318bdbbd1dba775f50a8f9c8eef596968bbbf6fccaf6980513a3a9e1",
    "qemu-system-loongarch64-11.1.3-linux-amd64.tar.gz": "7565dd0c9f858fc8d3f64c8e9deae6c898808b42df3fa3fe9c9d3b8ae6acb870",
    "qemu-system-ppc64-11.1.3-linux-amd64.tar.gz": "1de62533d31f6d05cba5fcfb891301348d0105832e28c6b427da0002b6a987e6",
    "qemu-system-riscv64-11.1.3-linux-amd64.tar.gz": "2eab9a546470adb7b6c08689f61d076aab6851e3c656bd9fd2747f32870192fa",
    "qemu-system-s390x-11.1.3-linux-amd64.tar.gz": "42397d673589ae13eb40a846c3922c45412ff36f5fbaafffecb8910a066bd688",
    "qemu-data-11.1.3-linux-amd64.tar.gz": "53208302ba2b5de795e4a8537456f1a5ad1477b8a68d801cc19316d584b6a52e",
    "tcg-arm64-Image": "cb63e8c4c81b61f5c43063387fdf41aead84d3a50d559e823c906985fd20c8de",
    "tcg-loongarch64-vmlinux": "68fb5e5244e0796d90fbd63a8922fde8c0d083a08842e5e0a8983601fee5d69c",
    "tcg-ppc64le-vmlinux": "148ed00e7bf58d6cf9631c1e03b768638f7330e802d02dea01f045065ff70e09",
    "tcg-riscv64-Image": "36b0c188cff8268665495f1bfb6d8742c37a3ad64ad3715f9b931013bb6e57f0",
    "tcg-s390x-bzImage": "139ccc540ec02ba8d1e457b07ec3daaeb1a272b045e8d5b45bfb5384f1d67d24",
}
PODOS_URL = f"https://github.com/PodUtils/podos/releases/download/{PODOS_TAG}/"

# Alpine 3.24.4 (the release of the build image), signed by the key of
# scripts/keys/0482D84022F52DF1C4E7CD43293ACD0907D9495A.asc. The
# SHA-256 values are the ones of latest-releases.yaml of each
# architecture.
ALPINE = "3.24.4"
ALPINE_URL = "https://dl-cdn.alpinelinux.org/alpine/v3.24/releases/"
ALPINE_SUMS = {
    "alpine-minirootfs-3.24.4-aarch64.tar.gz": "4b14c18f7e90a063b61462ea1462a5732c154bf6adad594974fe6487cd98a8de",
    "alpine-minirootfs-3.24.4-armhf.tar.gz": "5d3c3debe55cbfca4f5b4252b0a3a7f75434bb6b6e3e1859fe917e02a4a326ed",
    "alpine-minirootfs-3.24.4-armv7.tar.gz": "2054061dafea7fe4cd38015701ee77119e780dd0382d0c32fad56986fe31b699",
    "alpine-minirootfs-3.24.4-loongarch64.tar.gz": "19b35a5f16364e553fea080c8829e8ee7f39d5082bae90a923138af2bac33626",
    "alpine-minirootfs-3.24.4-ppc64le.tar.gz": "1d3b4cf358653265f42e2b465fd2e3ab44966ab20eacda3dd6da4bcf5efe4f53",
    "alpine-minirootfs-3.24.4-riscv64.tar.gz": "010683db6c73b3ad1c334fc8f93f64ae748ef67ae6d69e964929aeaf8517bff3",
    "alpine-minirootfs-3.24.4-s390x.tar.gz": "a9ca217e1f040091f12fe194f2571ba213b67b58df0bb97483ff67b7fb844a20",
    # The kernel of a 32-bit ARM guest: linux-virt of aarch64 (6.18.60)
    # has CONFIG_COMPAT and runs the programs of armv7 and armv6 under
    # qemu-system-aarch64. podos has no qemu-system-arm, and its
    # tcg-arm64 kernel has no CONFIG_COMPAT.
    "alpine-netboot-3.24.4-aarch64.tar.gz": "9d10f909d41b8393a80a645e9e2af761fcb1f29b986799edeedfa269c359745e",
}
# The image that runs apk on the host (the image of pkg.toml).
IMAGE = "docker.io/library/alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf"

# HOST: qemu, args, console, alpine, kernel, modules, personality (a
# command that runs check.sh: linux32 gives `uname -m` armv8l, a name of
# the host in scripts/pkg.py).
GUESTS = {
    "arm64": ("aarch64", "-M virt -cpu max", "ttyAMA0", "aarch64", "tcg-arm64-Image", "", ""),
    "armv7": ("aarch64", "-M virt -cpu max", "ttyAMA0", "armv7", "vmlinuz-virt", "tun", "linux32"),
    "armv6": ("aarch64", "-M virt -cpu max", "ttyAMA0", "armhf", "vmlinuz-virt", "tun", "linux32"),
    "riscv64": ("riscv64", "-M virt", "ttyS0", "riscv64", "tcg-riscv64-Image", "", ""),
    "ppc64le": ("ppc64", "-M pseries -cpu power9", "hvc0", "ppc64le", "tcg-ppc64le-vmlinux", "", ""),
    "s390x": ("s390x", "-M s390-ccw-virtio", "ttysclp0", "s390x", "tcg-s390x-bzImage", "", ""),
    "loongarch64": ("loongarch64", "-M virt -cpu la464 -device virtio-rng-pci", "ttyS0", "loongarch64",
                    "tcg-loongarch64-vmlinux", "", ""),
}
FIELDS = ("qemu", "args", "console", "alpine", "kernel", "modules", "personality")
MARK = "@gc "
END = re.compile(r"^@gc-end (user|root) (\d+)$")


class Usage(Exception):
    pass


def guest(host: str) -> tuple:
    if host not in GUESTS:
        raise Usage(f"no guest for the host {host}: one of {sorted(GUESTS)}")
    return GUESTS[host]


def pins(host: str) -> list[str]:
    qemu, _, _, alpine, kernel, _, _ = guest(host)
    out = []
    for f in (f"qemu-system-{qemu}-11.1.3-linux-amd64.tar.gz", "qemu-data-11.1.3-linux-amd64.tar.gz", kernel):
        if f in PODOS:
            out.append(f"podos\t{PODOS[f]}\t{PODOS_URL}{f}")
    root = f"alpine-minirootfs-{ALPINE}-{alpine}.tar.gz"
    out.append(f"alpine\t{ALPINE_SUMS[root]}\t{ALPINE_URL}{alpine}/{root}")
    if kernel not in PODOS:
        nb = f"alpine-netboot-{ALPINE}-aarch64.tar.gz"
        out.append(f"alpine\t{ALPINE_SUMS[nb]}\t{ALPINE_URL}aarch64/{nb}")
    out.append(f"image\t-\t{IMAGE}")
    return out


def native(recipe: Path, host: str) -> None:
    p = recipe / "scripts" / "pkg.py"
    text = p.read_text()
    want = pkg.HOSTS[host]
    if not want[4]:
        return
    old = "(" + ", ".join(f'"{v}"' for v in want) + ")"
    new = "(" + ", ".join(f'"{v}"' for v in want[:4]) + ', "")'
    if text.count(old) != 1:
        raise Usage(f"{p}: no single entry {old} of the host {host}")
    p.write_text(text.replace(old, new))


class Cpio:
    """A writer of the cpio format newc. Each owner is root (0:0)."""

    def __init__(self, out):
        self.out = out
        self.ino = 1

    def entry(self, name: str, mode: int, data: bytes = b"", rdev: tuple = (0, 0), mtime: int = 0) -> None:
        nm = name.encode() + b"\0"
        nlink = 2 if stat.S_ISDIR(mode) else 1
        fields = (self.ino, mode, 0, 0, nlink, mtime, len(data), 0, 0, rdev[0], rdev[1], len(nm), 0)
        self.ino += 1
        head = b"070701" + b"".join(b"%08X" % v for v in fields)
        self.out.write(head + nm)
        self.out.write(b"\0" * (-(len(head) + len(nm)) % 4))
        self.out.write(data)
        self.out.write(b"\0" * (-len(data) % 4))

    def end(self) -> None:
        self.entry("TRAILER!!!", 0)


def cpio(out: Path, tar: Path, overlay: Path) -> int:
    over = {}
    for p in sorted(overlay.rglob("*")):
        over[p.relative_to(overlay).as_posix()] = p
    seen = set()
    n = 0
    with open(out, "wb") as f, tarfile.open(tar) as t:
        w = Cpio(f)
        members = {m.name: m for m in t.getmembers()}
        for m in t.getmembers():
            name = m.name.lstrip("./").rstrip("/") if m.name not in (".", "./") else ""
            if not name or name in seen or name in over:
                continue
            seen.add(name)
            perm = m.mode & 0o7777
            if m.isdir():
                w.entry(name, stat.S_IFDIR | perm, mtime=m.mtime)
            elif m.issym():
                w.entry(name, stat.S_IFLNK | 0o777, m.linkname.encode(), mtime=m.mtime)
            elif m.islnk():
                src = members.get(m.linkname) or members.get("./" + m.linkname.lstrip("./"))
                if src is None:
                    raise Usage(f"{tar}: {m.name} links to a missing member {m.linkname}")
                w.entry(name, stat.S_IFREG | perm, t.extractfile(src).read(), mtime=m.mtime)
            elif m.isfile():
                w.entry(name, stat.S_IFREG | perm, t.extractfile(m).read(), mtime=m.mtime)
            elif m.ischr() or m.isblk():
                kind = stat.S_IFCHR if m.ischr() else stat.S_IFBLK
                w.entry(name, kind | perm, rdev=(m.devmajor, m.devminor), mtime=m.mtime)
            else:
                continue
            n += 1
        # The initial console of the kernel: /dev/console before devtmpfs.
        for name, mode, rdev in (("dev", stat.S_IFDIR | 0o755, (0, 0)),
                                 ("dev/console", stat.S_IFCHR | 0o600, (5, 1))):
            if name not in seen and name not in over:
                w.entry(name, mode, rdev=rdev)
                seen.add(name)
        for name, p in over.items():
            st = p.lstat()
            perm = st.st_mode & 0o7777
            if p.is_symlink():
                w.entry(name, stat.S_IFLNK | 0o777, str(p.readlink()).encode())
            elif p.is_dir():
                w.entry(name, stat.S_IFDIR | perm)
            else:
                w.entry(name, stat.S_IFREG | perm, p.read_bytes())
            n += 1
        w.end()
    return n


def console(host: str, text: str) -> list[str]:
    logs: dict[str, list[str]] = {}
    ends: dict[str, int] = {}
    for raw in text.splitlines():
        r = raw.replace("\r", "")
        m = END.match(r)
        if m:
            ends[m.group(1)] = int(m.group(2))
            continue
        for who in ("user", "root"):
            head = f"{MARK}{who}: "
            if r.startswith(head):
                logs.setdefault(who, []).append(r[len(head):])
    out = []
    for who in ("user", "root"):
        scope = host if who == "user" else f"{host}/root"
        if who not in logs and who not in ends:
            continue
        if who not in ends:
            out.append(verify_release.line(scope, "check", "fail",
                                           "the guest gave no end marker (a timeout, a panic or no power off)"))
            continue
        out += [r.replace(f"{host}\t", f"{scope}\t", 1) if who == "root" else r
                for r in verify_release.checklog(host, "\n".join(logs.get(who, [])), ends[who])]
    if not out:
        out.append(verify_release.line(host, "check", "fail", "the console has no result of the guest"))
    return out


def classify(sums: str, release: str, host: str) -> list[str]:
    out = []
    for r in sums.splitlines():
        f = r.split()
        if not f:
            continue
        n = f[-1].lstrip("*")
        if f"-{release}-linux-" in n:
            if n.split(f"-{release}-linux-", 1)[1].startswith(f"{host}."):
                out.append(f"dist {n}")
        elif any(f"-{release}-{w}." in n or f"-{release}-{w}-" in n for w in pkg.HOSTS if w.startswith("windows-")):
            # The files of a Windows pseudo-host (T-033) are not of a
            # Linux host and are not source.
            continue
        elif n == "release-index.json":
            out.append(f"meta {n}")
        elif "-Linux-" in n or n.startswith("SHA256SUMS") or n.endswith(".attestation.jsonl"):
            continue
        else:
            out.append(f"source {n}")
    return out


def main(argv: list[str]) -> int:
    if not argv:
        raise Usage("no command")
    cmd, args = argv[0], argv[1:]
    if cmd == "host" and len(args) == 2:
        if args[1] not in FIELDS:
            raise Usage(f"host HOST FIELD: FIELD of {FIELDS}")
        print(guest(args[0])[FIELDS.index(args[1])])
    elif cmd == "pins" and len(args) == 1:
        print("\n".join(pins(args[0])))
    elif cmd == "native" and len(args) == 2:
        native(Path(args[0]), args[1])
    elif cmd == "cpio" and len(args) == 3:
        n = cpio(Path(args[0]), Path(args[1]), Path(args[2]))
        print(f"guest: {n} entries in {args[0]}")
    elif cmd == "console" and len(args) == 2:
        guest(args[0])
        print("\n".join(console(args[0], Path(args[1]).read_text(errors="replace"))))
    elif cmd == "classify" and len(args) == 3:
        if args[2] not in pkg.HOSTS:
            raise Usage(f"no host {args[2]}: one of {sorted(pkg.HOSTS)}")
        print("\n".join(classify(Path(args[0]).read_text(), args[1], args[2])))
    else:
        raise Usage(f"unknown command or arguments: {' '.join(argv)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Usage as e:
        print(f"guest_check: {e}", file=sys.stderr)
        sys.exit(64)
