"""Check the scripts in the archives of a build against the policy (T-022).

    python3 -I scripts/check-scripts.py PKGDIR ARCHIVE...

A script is a regular file of an archive whose first two bytes are `#!`.
Its interpreter is the first word after `#!` (`/bin/sh`, `/bin/bash`,
`/usr/bin/env`). Each script must match a line of PKGDIR/scripts.txt:

    PATTERN INTERPRETER REASON

PATTERN is a shell pattern of the member path (`./bin/wg-quick`,
`./share/git-core/templates/hooks/*.sample`; `*` also matches `/`),
INTERPRETER is the interpreter of the script, and REASON tells why the
archive keeps the script. A `#` starts a comment line. With no file
scripts.txt, the archives must hold no script.

The check fails on a script that matches no line, and on a line that
matches no script of the archives. It runs `sh -n` on each script of
`/bin/sh` and `bash -n` on each script of `/bin/bash` (when the host has
bash): a syntax error fails. Exit 0 when each script passes; else 1.
"""

import fnmatch
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile


def die(msg):
    print(f"check-scripts: {msg}", file=sys.stderr)
    sys.exit(1)


def policy(pkgdir):
    """The lines of scripts.txt as (pattern, interpreter, reason)."""
    path = os.path.join(pkgdir, "scripts.txt")
    rules = []
    if not os.path.exists(path):
        return rules
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            words = line.split(None, 2)
            if len(words) < 3 or not words[0].startswith("./") or not words[1].startswith("/"):
                die(f"{path}:{n}: not 'PATTERN INTERPRETER REASON': {line}")
            rules.append((words[0], words[1], words[2]))
    return rules


def scripts(archive):
    """Each script of the archive as (member, interpreter, bytes)."""
    out = []
    with tarfile.open(archive) as t:
        for m in t:
            if not m.isfile():
                continue
            f = t.extractfile(m)
            if f.read(2) != b"#!":
                continue
            data = b"#!" + f.read()
            words = data[2:].split(b"\n", 1)[0].split()
            interp = words[0].decode("utf-8", "replace") if words else ""
            name = m.name if m.name.startswith("./") else "./" + m.name
            out.append((name, interp, data))
    return out


def syntax(shell, data, where):
    """Run `SHELL -n` on the script; die on a syntax error."""
    with tempfile.NamedTemporaryFile(suffix=".sh") as f:
        f.write(data)
        f.flush()
        r = subprocess.run([shell, "-n", f.name], capture_output=True, text=True)
    if r.returncode != 0:
        die(f"{where}: {shell} -n fails: {r.stderr.strip()}")


def main(argv):
    if len(argv) < 2:
        print("usage: check-scripts.py PKGDIR ARCHIVE...", file=sys.stderr)
        return 2
    pkgdir, archives = argv[0], argv[1:]
    rules = policy(pkgdir)
    used = set()
    n = 0
    for a in archives:
        for name, interp, data in scripts(a):
            where = f"{os.path.basename(a)}: {name}"
            hit = [i for i, r in enumerate(rules) if fnmatch.fnmatchcase(name, r[0]) and r[1] == interp]
            if not hit:
                die(f"{where} is a script of '{interp}' and no line of scripts.txt names it (T-022)")
            used.add(hit[0])
            if interp == "/bin/sh":
                syntax("sh", data, where)
            elif interp == "/bin/bash" and shutil.which("bash"):
                syntax("bash", data, where)
            print(f"check-scripts: {where}: {interp}: {rules[hit[0]][2]}")
            n += 1
    for i, r in enumerate(rules):
        if i not in used:
            die(f"the line '{r[0]} {r[1]}' of scripts.txt matches no script")
    print(f"check-scripts: {n} scripts, each one in scripts.txt")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
