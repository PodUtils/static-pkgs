#!/usr/bin/env python3
"""Give each input file of the static link of a Rust binary its owner.

  python3 -I cargo-linked.py INPUTS MESSAGES METADATA TARGET OWNER CRATE VENDOR ROWS OTHER

INPUTS: the input files of the link, one in each line
(scripts/link-inputs.py). MESSAGES: the JSON messages of cargo
(--message-format=json). METADATA: the output of cargo metadata. TARGET:
the target directory of cargo. OWNER: the name of the package of
static-pkgs. CRATE, VENDOR: the source assets of the main crate and of
the vendored crates.

ROWS gets one line FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE for
each file of a crate: an rlib or an object of a crate, a library that a
build script of a crate wrote, an object of the final link of rustc. The
licence is the one of Cargo.toml of the crate. OTHER gets each other file
(a file of the system, as the standard library of Rust or musl).

The objects that rustc writes for the final link (the codegen units of
the binary, symbols.o in a temporary directory that -C save-temps keeps)
belong to the main crate. Exit 1 when a file of TARGET has no crate.
"""

import json
import sys

if len(sys.argv) != 10:
    print(__doc__.strip().splitlines()[2], file=sys.stderr)
    sys.exit(2)
inputs, messages, metadata, target, owner, crate, vendor, rows_out, other_out = sys.argv[1:]
target = target.rstrip("/") + "/"

meta = json.load(open(metadata, encoding="utf-8"))
packages = {p["id"]: p for p in meta["packages"]}
root = meta["resolve"]["root"]
if root not in packages:
    sys.exit(f"cargo-linked: no root package in {metadata}")

files, out_dirs = {}, {}
for line in open(messages, encoding="utf-8"):
    if not line.startswith("{"):
        continue
    m = json.loads(line)
    if m.get("reason") == "compiler-artifact":
        for f in m.get("filenames", []):
            files[f] = m["package_id"]
    elif m.get("reason") == "build-script-executed" and m.get("out_dir"):
        out_dirs[m["out_dir"].rstrip("/") + "/"] = m["package_id"]


def package_of(path: str) -> str | None:
    if path in files:
        return files[path]
    for d, pid in out_dirs.items():
        if path.startswith(d):
            return pid
    # The codegen units of the final binary (deps/NAME-HASH.*.o) and the
    # temporary symbols.o of rustc.
    if path.startswith(target) and path.endswith(".o") and "/deps/" in path:
        return root
    if path.startswith("/tmp/rustc") and path.endswith("/symbols.o"):
        return root
    return None


rows, other, bad = [], [], []
for path in open(inputs, encoding="utf-8").read().split():
    pid = package_of(path)
    if pid is None:
        if path.startswith(target):
            bad.append(path)
        else:
            other.append(path)
        continue
    p = packages.get(pid)
    if p is None:
        bad.append(f"{path} ({pid})")
        continue
    source = vendor if p.get("source") else crate
    lic = p.get("license") or "unknown"
    rows.append(f"{path}\t{owner}\t{p['name']}-{p['version']}\t{lic}\t{source}")
if bad:
    sys.exit("cargo-linked: no crate for: " + " ".join(bad))
with open(rows_out, "w", encoding="utf-8") as f:
    f.write("".join(r + "\n" for r in sorted(rows)))
with open(other_out, "w", encoding="utf-8") as f:
    f.write("".join(o + "\n" for o in sorted(other)))
