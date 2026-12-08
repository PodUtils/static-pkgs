#!/usr/bin/env python3
"""The self-test of scripts/pkg.py: the owner of the files of a package
is the name of that package, for each package, not only qemu; a package
with moved-to is not publishable.

  python3 -I scripts/pkg_test.py

Each case writes a package in a temporary directory and runs the check
and `linked` of pkg.py on it. Exit 0 when each case passes, else 1.
"""

import subprocess
import sys
import tempfile
from pathlib import Path

PKG = Path(__file__).resolve().parent / "pkg.py"

TOML = """name = "{name}"
version = "1.0"
summary = "a test"
licence = "{licence}"
hosts = ["amd64"]

[source]
repo = "https://example.org/demo.git"
ref = "v1.0"
commit = "0123456789abcdef0123456789abcdef01234567"

[build]
image = "docker.io/library/alpine:3@sha256:{digest}"
script = "build.sh"
check = "check.sh"

[[exception]]
owner = "{exception}"
reason = "the test"
"""

# name, licence, exception owner, owner in linked.txt, source, faults of
# check, exit of linked.
CASES = [
    ("demo", "MIT", "apk:gcc", "demo", "-", 0, 0),
    ("demo", "GPL-2.0-only", "apk:gcc", "demo", "-", 0, 1),
    ("demo", "GPL-2.0-only", "demo", "demo", "-", 0, 0),
    ("demo", "MIT", "qemu", "demo", "-", 1, None),
    ("demo", "MIT", "apk:gcc", "qemu", "-", 0, 1),
    ("qemu", "GPL-2.0-only", "apk:gcc", "qemu", "-", 0, 1),
    ("node", "MIT", "apk:gcc", "node", "-", 0, 0),
]


def run(*args: str) -> int:
    return subprocess.run([sys.executable, "-I", str(PKG), *args],
                          capture_output=True, text=True).returncode


def main() -> int:
    bad = 0
    for i, (name, licence, exc, owner, source, check_rc, linked_rc) in enumerate(CASES):
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp) / name
            d.mkdir()
            (d / "pkg.toml").write_text(TOML.format(name=name, licence=licence, exception=exc,
                                                    digest="0" * 64))
            (d / "build.sh").write_text("")
            (d / "check.sh").write_text("")
            linked = Path(tmp) / "linked.txt"
            linked.write_text(f"/work/a.o\t{owner}\t1.0\t-\t{source}\n")
            got = run("check", str(d))
            ok = got == check_rc
            if ok and linked_rc is not None:
                got = run("linked", str(d), str(linked), tmp)
                ok = got == linked_rc
            if not ok:
                print(f"pkg_test: case {i} {CASES[i]}: exit {got}")
                bad += 1
    # publishable: exit 0 with no moved-to, 1 with moved-to, and check
    # refuses a moved-to that is not OWNER/REPO.
    moved = [("", "publishable", 0), ('moved-to = "PodUtils/podos"\n', "publishable", 1),
             ('moved-to = "podos"\n', "check", 1)]
    for head, cmd, want in moved:
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp) / "demo"
            d.mkdir()
            (d / "pkg.toml").write_text(head + TOML.format(name="demo", licence="MIT", exception="apk:gcc",
                                                           digest="0" * 64))
            (d / "build.sh").write_text("")
            (d / "check.sh").write_text("")
            got = run(cmd, str(d))
            if got != want:
                print(f"pkg_test: {cmd} with {head.strip() or 'no moved-to'}: exit {got}, not {want}")
                bad += 1
    print(f"pkg_test: {len(CASES) + len(moved)} cases, {bad} faults")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
