#!/usr/bin/env python3
"""The helper of scripts/verify-release.sh: the parts with no network.

  python3 -I scripts/verify_release.py tag-names TAG
  python3 -I scripts/verify_release.py assets JSON...
  python3 -I scripts/verify_release.py pkg TOML KEY
  python3 -I scripts/verify_release.py sums DIR ASSETS
  python3 -I scripts/verify_release.py bare DIR XDIR TOML RELEASE
  python3 -I scripts/verify_release.py checklog HOST LOG RC
  python3 -I scripts/verify_release.py matrix RESULTS
  python3 -I scripts/verify_release.py runnable FILE [BINFMT]
  python3 -I scripts/verify_release.py elf-host HOST LIST OTHER
  python3 -I scripts/verify_release.py moved TOML...
  python3 -I scripts/verify_release.py freeze RESULTS REPO

tag-names: the possible pairs NAME<TAB>RELEASE of the tag NAME-RELEASE,
the longest NAME first.
assets: one line NAME<TAB>DIGEST<TAB>SIZE for each asset of the JSON of
the API of GitHub (a release, or a page of its assets). DIGEST is "-"
when the API gives none.
pkg: one value of pkg.toml (one line for each item of a list), with the
defaults of scripts/assemble.sh: set "full", bare "*", build.check
"check.sh".
sums: check each file of DIR against DIR/SHA256SUMS, and against the
digest and the size of ASSETS (the output of assets).
bare: the rule of the bare assets of scripts/assemble.sh. XDIR holds
one directory for each archive NAME-RELEASE-linux-HOST.tar.gz, with the
name of the archive, unpacked. Each ./bin/PROG of an archive of a host of
TOML that is a regular file (not a symbolic link), with a name of only
A-Z a-z 0-9 . _ - (no leading dot) that matches a pattern of `bare`,
must be the asset PROG-UNAME-Linux-SET of DIR with the same bytes. Each
asset PROG-UNAME-Linux-SET must come from such a member, or from a
symbolic link or a name with + with the same bytes (the rule before
2026-12-04).
checklog: the state of each line "check: ..." of the output LOG of a
check.sh that ended with the exit code RC.
matrix: the summary of RESULTS (the lines of the other commands).
moved: the moved-to of the first TOML that has it (pkg.toml at the tag,
then on main), or nothing (T-018).
freeze: print RESULTS with the state frozen for each fault of bundle,
index and bare: the package moved to REPO, and its old releases stay for
their pins. A fault of sums, digest, static or check stays.
runnable: exit 0 when the kernel of this machine runs the ELF file FILE:
its class and machine are the ones of python3 (x86_64 also runs i386),
or an enabled entry of binfmt_misc (BINFMT, default
/proc/sys/fs/binfmt_misc) matches its first bytes. Else exit 1. A probe
by a run is not safe: on ENOEXEC, execvp runs the file with /bin/sh.
elf-host: print each ELF file of LIST (one path on each line) with the
class and the machine of HOST; write the others (the firmware of a guest,
as hppa-firmware64.img of qemu) to OTHER.

Each result line is SCOPE<TAB>CHECK<TAB>STATE<TAB>DETAIL. SCOPE is
"release" or a host. STATE is pass, fail, absent (a fault), skip-env (the
check printed an environmental skip) or untested. matrix exits 1 when a
line has the state fail or absent, else 0. Each command exits 64 on a
usage error.
"""

import fnmatch
import hashlib
import json
import os
import re
import sys
import tomllib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pkg  # noqa: E402  (scripts/pkg.py: HOSTS)

TAG = re.compile(r"^[a-z0-9][a-z0-9-]*-[0-9]+(?:\.[0-9]+)*$")
SAFE = re.compile(r"^[A-Za-z0-9._-]+$")
# An environmental skip: "check: ... skip ..." or "... is skipped". The
# word "skips" (rg skips hidden files) is a result, not a skip.
SKIP = re.compile(r"\bskip(?:ped)?\b", re.IGNORECASE)
STATES = ("pass", "fail", "absent", "skip-env", "untested", "frozen")
FROZEN = ("bundle", "index", "bare")
FAULTS = ("fail", "absent")
# The state of a cell of the matrix: the first of this order that a line
# of the cell has.
ORDER = ("fail", "absent", "frozen", "untested", "skip-env", "pass")
RELEASE_CHECKS = ("sums", "digest", "bundle", "index")
HOST_CHECKS = ("static", "bare", "check")
HEAD = "check: "


class Usage(Exception):
    pass


def line(scope: str, check: str, state: str, detail: str) -> str:
    detail = " ".join(detail.split())
    return f"{scope}\t{check}\t{state}\t{detail}"


def tag_names(tag: str) -> list[tuple[str, str]]:
    if not TAG.match(tag):
        raise Usage(f"{tag!r} is not a tag NAME-VERSION[.N]")
    parts = tag.split("-")
    out = []
    for i in range(len(parts) - 1, 0, -1):
        name, rel = "-".join(parts[:i]), "-".join(parts[i:])
        if re.match(r"^[0-9]+(?:\.[0-9]+)*$", rel) and re.match(r"^[a-z0-9][a-z0-9-]*$", name):
            out.append((name, rel))
    return out


def assets(docs: list) -> list[tuple[str, str, int]]:
    out = []
    for d in docs:
        items = d.get("assets", []) if isinstance(d, dict) else d
        for a in items:
            out.append((a["name"], a.get("digest") or "-", int(a.get("size", -1))))
    seen = {}
    for a in out:
        seen.setdefault(a[0], a)
    return sorted(seen.values())


def pkg_value(toml: dict, key: str) -> list[str]:
    defaults = {"set": "full", "bare": "*", "build.check": "check.sh"}
    v = toml
    for k in key.split("."):
        if not isinstance(v, dict) or k not in v:
            if key in defaults:
                return [defaults[key]]
            raise Usage(f"pkg.toml has no {key}")
        v = v[k]
    return [str(x) for x in v] if isinstance(v, list) else [str(v)]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def read_sums(path: Path) -> dict[str, str]:
    out = {}
    for n, row in enumerate(path.read_text().splitlines(), 1):
        m = re.match(r"^([0-9a-f]{64}) [ *](.+)$", row)
        if not m:
            raise ValueError(f"SHA256SUMS line {n} is not HASH  NAME")
        out[m.group(2)] = m.group(1)
    return out


def sums(d: Path, listed: list[tuple[str, str, int]]) -> list[str]:
    """Each file against SHA256SUMS, the API digest and the API size."""
    out = []
    if not (d / "SHA256SUMS").is_file():
        return [line("release", "sums", "absent", "no SHA256SUMS")]
    try:
        want = read_sums(d / "SHA256SUMS")
    except ValueError as e:
        return [line("release", "sums", "fail", str(e))]
    got = {}
    bad = 0
    for name, h in sorted(want.items()):
        f = d / name
        if not f.is_file():
            # GitHub changes + to . in the name of an asset.
            alt = name.replace("+", ".")
            why = f" (GitHub renamed it {alt})" if alt != name and (d / alt).is_file() else ""
            out.append(line("release", "sums", "fail", f"{name} of SHA256SUMS is not an asset{why}"))
            bad += 1
            continue
        got[name] = sha256(f)
        if got[name] != h:
            out.append(line("release", "sums", "fail", f"{name}: SHA-256 {got[name]}, not {h}"))
            bad += 1
    # The signature of SHA256SUMS: the bundle, or the attestation of the
    # first releases (TAG.attestation.jsonl).
    own = {"SHA256SUMS", "SHA256SUMS.sigstore.json"}
    for name, _, _ in listed:
        if name not in want and name not in own and not name.endswith(".attestation.jsonl"):
            out.append(line("release", "sums", "fail", f"the asset {name} is not in SHA256SUMS"))
            bad += 1
    if not bad:
        out.append(line("release", "sums", "pass", f"{len(want)} files"))
    nd = bad = 0
    for name, digest, size in listed:
        f = d / name
        if not f.is_file():
            out.append(line("release", "digest", "fail", f"the asset {name} is not downloaded"))
            bad += 1
            continue
        if size >= 0 and f.stat().st_size != size:
            out.append(line("release", "digest", "fail", f"{name}: {f.stat().st_size} bytes, the API gives {size}"))
            bad += 1
        if digest == "-":
            continue
        nd += 1
        h = got.get(name) or sha256(f)
        if digest != f"sha256:{h}":
            out.append(line("release", "digest", "fail", f"{name}: sha256:{h}, the API gives {digest}"))
            bad += 1
    if not bad:
        if nd:
            out.append(line("release", "digest", "pass", f"{nd} digests of the API"))
        else:
            out.append(line("release", "digest", "untested", "the API gives no digest"))
    return out


def bare_ok(prog: str, patterns: list[str]) -> bool:
    """The rule of scripts/assemble.sh for the name of a bare asset."""
    if prog.startswith(".") or not SAFE.match(prog):
        return False
    return any(fnmatch.fnmatchcase(prog, p) for p in patterns)


def bare(d: Path, xdir: Path, toml: dict, release: str) -> list[str]:
    hosts = pkg_value(toml, "hosts")
    set_name = pkg_value(toml, "set")[0]
    patterns = pkg_value(toml, "bare")
    names = {p.name for p in d.iterdir() if p.is_file()}
    want: dict[str, tuple[str, str, str, Path]] = {}
    # A symbolic link or a name with + had a bare asset by the rule of
    # assemble.sh before 2026-12-04 (da78669, 853ffca).
    older: dict[str, Path] = {}
    nolder = {h: 0 for h in hosts}
    out = []
    count = {h: 0 for h in hosts}
    bad = {h: 0 for h in hosts}
    unames = {}
    for h in hosts:
        if h not in pkg.HOSTS:
            out.append(line(h, "bare", "fail", f"{h} is not a host of scripts/pkg.py"))
            bad[h] += 1
            continue
        m = pkg.HOSTS[h][3]
        unames[m] = h
        for a in sorted(n for n in names if n.endswith(f"-{release}-linux-{h}.tar.gz")):
            x = xdir / a
            b = x / "bin"
            if not b.is_dir() or b.is_symlink():
                continue
            for f in sorted(b.iterdir()):
                t = Path(os.path.realpath(f))
                if not t.is_relative_to(Path(os.path.realpath(x))):
                    out.append(line(h, "bare", "fail", f"./bin/{f.name} of {a} leaves the archive"))
                    bad[h] += 1
                    continue
                n = f"{f.name}-{m}-Linux-{set_name}"
                if not t.is_file():
                    continue
                # A script (#!) gets no bare asset (assemble.sh, T-022).
                with open(t, "rb") as fh:
                    if fh.read(2) == b"#!":
                        continue
                if f.is_symlink() or not bare_ok(f.name, patterns):
                    older[n] = t
                    continue
                if n in want:
                    out.append(line(h, "bare", "fail", f"two archives give the bare asset {n}"))
                    bad[h] += 1
                    continue
                want[n] = (h, f.name, a, t)
    for n, (h, prog, a, t) in sorted(want.items()):
        if n not in names:
            out.append(line(h, "bare", "fail", f"no bare asset {n} for ./bin/{prog} of {a}"))
            bad[h] += 1
        elif sha256(d / n) != sha256(t):
            out.append(line(h, "bare", "fail", f"{n} is not ./bin/{prog} of {a}"))
            bad[h] += 1
        else:
            count[h] += 1
    for n in sorted(names - set(want)):
        m = re.match(r"^(.+)-([A-Za-z0-9_]+)-Linux-([A-Za-z0-9_.-]+)$", n)
        if not m or m.group(2) not in unames:
            continue
        h = unames[m.group(2)]
        if n in older and sha256(d / n) == sha256(older[n]):
            nolder[h] += 1
            continue
        out.append(line(h, "bare", "fail", f"the bare asset {n} is no ./bin member of an archive of {h}"))
        bad[h] += 1
    for h in hosts:
        if not bad[h]:
            why = f", {nolder[h]} of a link or a name with + (the rule before 2026-12-04)" if nolder[h] else ""
            out.append(line(h, "bare", "pass", f"{count[h]} bare assets{why}"))
    return out


def checklog(host: str, text: str, rc: int) -> list[str]:
    """One state for each line "check: ..." of the output of check.sh."""
    rows = [r for r in text.splitlines() if r.startswith(HEAD)]
    out = []
    for r in rows:
        state = "skip-env" if SKIP.search(r[len(HEAD):]) else "pass"
        out.append(line(host, "check", state, r[len(HEAD):]))
    if rc != 0:
        last = [r for r in text.splitlines() if r.strip()]
        why = last[-1] if last else "no output"
        if out and rows and why == rows[-1]:
            out.pop()
        if why.startswith(HEAD):
            why = why[len(HEAD):]
        out.append(line(host, "check", "fail", f"exit {rc}: {why}"))
    elif not out:
        out.append(line(host, "check", "pass", "exit 0, no line check:"))
    return out


def read_results(text: str) -> list[tuple[str, str, str, str]]:
    out = []
    for n, r in enumerate(text.splitlines(), 1):
        f = r.split("\t", 3)
        if len(f) != 4 or f[2] not in STATES:
            raise Usage(f"result line {n} is not SCOPE CHECK STATE DETAIL: {r!r}")
        out.append((f[0], f[1], f[2], f[3]))
    return out


def cell(rows: list, scope: str, check: str) -> str:
    got = {r[2] for r in rows if r[0] == scope and r[1] == check}
    for s in ORDER:
        if s in got:
            return s
    return "untested"


def matrix(rows: list) -> tuple[list[str], int]:
    out = []
    rel = [f"{c}={cell(rows, 'release', c)}" for c in RELEASE_CHECKS]
    out.append("release: " + " ".join(rel))
    hosts = []
    for r in rows:
        if r[0] != "release" and r[0] not in hosts:
            hosts.append(r[0])
    order = [h for h in pkg.HOSTS if h in hosts] + [h for h in hosts if h not in pkg.HOSTS]
    w = max([len(h) for h in order] + [4])
    out.append(f"{'host':<{w}}  " + "  ".join(f"{c:<8}" for c in HOST_CHECKS))
    for h in order:
        out.append(f"{h:<{w}}  " + "  ".join(f"{cell(rows, h, c):<8}" for c in HOST_CHECKS))
    frozen = [r for r in rows if r[2] == "frozen"]
    if frozen:
        out.append(f"frozen (no new release here, T-018): {len(frozen)}")
        out += [f"  {r[0]} {r[1]}: {r[3]}" for r in frozen]
    skips = [r for r in rows if r[2] == "skip-env"]
    if skips:
        out.append(f"environmental skips: {len(skips)}")
        out += [f"  {r[0]} {r[1]}: {r[3]}" for r in skips]
    faults = [r for r in rows if r[2] in FAULTS]
    out.append(f"faults: {len(faults)}")
    out += [f"  {r[0]} {r[1]} {r[2]}: {r[3]}" for r in faults]
    return out, (1 if faults else 0)


# The ELF class and machine (e_machine) of each host of scripts/pkg.py; a
# Windows pseudo-host has no ELF file (0, 0).
MACHINES = {"amd64": (2, 62), "arm64": (2, 183), "i686": (1, 3), "armv7": (1, 40),
            "armv6": (1, 40), "riscv64": (2, 243), "ppc64le": (2, 21), "s390x": (2, 22),
            "loongarch64": (2, 258), "windows-amd64": (0, 0)}


def elf_kind(head: bytes) -> tuple[int, int] | None:
    """The class and the machine (e_machine) of an ELF header."""
    if len(head) < 20 or head[:4] != b"\x7fELF":
        return None
    order = "little" if head[5] == 1 else "big"
    return head[4], int.from_bytes(head[18:20], order)


def binfmt_match(head: bytes, entry: str) -> bool:
    """One entry of binfmt_misc (its text) matches the bytes."""
    rows = dict(r.split(" ", 1) for r in entry.splitlines() if " " in r)
    if "enabled" not in entry.splitlines() or "magic" not in rows:
        return False
    off = int(rows.get("offset", "0"))
    magic = bytes.fromhex(rows["magic"])
    mask = bytes.fromhex(rows.get("mask", "ff" * len(magic)))
    got = head[off:off + len(magic)]
    if len(got) != len(magic):
        return False
    return all((g & k) == (m & k) for g, m, k in zip(got, magic, mask))


def runnable(path: Path, binfmt: Path) -> bool:
    with open(path, "rb") as f:
        head = f.read(128)
    kind = elf_kind(head)
    if kind is None:
        return False
    with open(sys.executable, "rb") as f:
        own = elf_kind(f.read(64))
    native = {own} if own else set()
    if own == (2, 62):
        native.add((1, 3))
    if kind in native:
        return True
    if not binfmt.is_dir() or "enabled" not in (binfmt / "status").read_text(errors="replace"):
        return False
    for e in sorted(binfmt.iterdir()):
        if e.name in ("register", "status") or not e.is_file():
            continue
        try:
            if binfmt_match(head, e.read_text(errors="replace")):
                return True
        except (OSError, ValueError):
            continue
    return False


def freeze(rows: list, repo: str) -> list[str]:
    out = []
    for scope, check, state, detail in rows:
        if check in FROZEN and state in FAULTS:
            state, detail = "frozen", f"moved to {repo}: {detail}"
        out.append(line(scope, check, state, detail))
    return out


def load_toml(path: str) -> dict:
    try:
        with open(path, "rb") as f:
            return tomllib.load(f)
    except (OSError, tomllib.TOMLDecodeError) as e:
        raise Usage(f"{path}: {e}") from e


def main(argv: list[str]) -> int:
    if not argv:
        raise Usage("no command")
    cmd, args = argv[0], argv[1:]
    rc = 0
    if cmd == "tag-names" and len(args) == 1:
        out = [f"{n}\t{r}" for n, r in tag_names(args[0])]
    elif cmd == "assets" and args:
        docs = []
        for a in args:
            with open(a, encoding="utf-8") as f:
                docs.append(json.load(f))
        out = [f"{n}\t{d}\t{s}" for n, d, s in assets(docs)]
    elif cmd == "pkg" and len(args) == 2:
        out = pkg_value(load_toml(args[0]), args[1])
    elif cmd == "sums" and len(args) == 2:
        listed = []
        for r in Path(args[1]).read_text().splitlines():
            n, d, s = r.split("\t")
            listed.append((n, d, int(s)))
        out = sums(Path(args[0]), listed)
    elif cmd == "bare" and len(args) == 4:
        out = bare(Path(args[0]), Path(args[1]), load_toml(args[2]), args[3])
    elif cmd == "checklog" and len(args) == 3:
        text = Path(args[1]).read_text(errors="replace")
        out = checklog(args[0], text, int(args[2]))
    elif cmd == "runnable" and len(args) in (1, 2):
        b = Path(args[1] if len(args) == 2 else "/proc/sys/fs/binfmt_misc")
        return 0 if runnable(Path(args[0]), b) else 1
    elif cmd == "elf-host" and len(args) == 3:
        if args[0] not in MACHINES:
            raise Usage(f"no ELF machine for the host {args[0]}")
        out, other = [], []
        for f in Path(args[1]).read_text().splitlines():
            with open(f, "rb") as h:
                (out if elf_kind(h.read(20)) == MACHINES[args[0]] else other).append(f)
        Path(args[2]).write_text("".join(f"{f}\n" for f in other))
    elif cmd == "moved" and args:
        got = [load_toml(a).get("moved-to") for a in args if Path(a).is_file()]
        out = [next((str(m) for m in got if m), "")]
    elif cmd == "freeze" and len(args) == 2:
        out = freeze(read_results(Path(args[0]).read_text()), args[1])
    elif cmd == "matrix" and len(args) == 1:
        out, rc = matrix(read_results(Path(args[0]).read_text()))
    else:
        raise Usage(f"unknown command or arguments: {' '.join(argv)}")
    for r in out:
        print(r)
    return rc


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Usage as e:
        print(f"verify_release: {e}", file=sys.stderr)
        sys.exit(64)
