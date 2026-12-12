#!/usr/bin/env python3
"""Prepare a local Tailscale tree or export one patch. No network.

ids prints each P number once in manifest order.
prepare UPSTREAM DEST [--before PATCH] replays the queue from the pinned
commit of a local Git repository into a new directory.
export TREE OUTPUT writes the last commit to a new file. Use the name of
an existing patch to replace it in the replay. Other names append a patch.
"""

import argparse
import importlib.util
import os
import re
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
MANIFEST = HERE.parent / "pkgs" / "tailscale-ws" / "pkg.toml"
spec = importlib.util.spec_from_file_location("source", HERE / "bump_tailscale_ws_source.py")
source = importlib.util.module_from_spec(spec)
spec.loader.exec_module(source)


def git(tree, *args, index=None):
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    if index is not None:
        env["GIT_INDEX_FILE"] = str(index)
    return subprocess.run(["git", *args], cwd=tree, env=env, check=True, stdout=subprocess.PIPE).stdout


def print_ids(args, src, patches):
    print(*source.ids(patches), sep="\n")


def prepare(args, src, patches):
    tree = args.dest
    if args.before and args.before not in {p.name for p in patches}:
        raise ValueError("no such patch in pkg.toml")
    if not args.upstream.is_dir():
        raise ValueError("supply a local upstream repository")
    tree.mkdir()
    git(tree, "init", "-q")
    git(tree, "config", "user.name", "Azathothas")
    git(tree, "config", "user.email", "ajamx101@gmail.com")
    git(tree, "fetch", "--quiet", "--no-tags", "--depth=1", str(args.upstream.resolve()), src["commit"])
    if git(tree, "rev-parse", "FETCH_HEAD^{commit}").decode().strip() != src["commit"]:
        raise ValueError("the fetched commit does not match pkg.toml")
    git(tree, "checkout", "-q", "--detach", "FETCH_HEAD")
    for patch in patches:
        if patch.name == args.before:
            break
        print(f"Apply {patch.name}", flush=True)
        git(tree, "apply", "--index", "--whitespace=nowarn", str(patch))
        git(tree, "commit", "--no-gpg-sign", "-q", "-m", patch.name)
    print(f"Ready in {tree}")


def export(args, src, patches):
    tree, out = args.tree, args.output
    if out.suffix != ".patch":
        raise ValueError("use an output file with suffix .patch")
    if git(tree, "status", "--porcelain"):
        raise ValueError("commit the changes before export")
    data = git(tree, "format-patch", "--zero-commit", "--no-signature", "-1", "--stdout", "HEAD")
    if not data or len(data.splitlines()) > 500:
        raise ValueError("the patch must have 1 to 500 lines")
    with tempfile.TemporaryDirectory() as d:
        candidate = Path(d) / out.name
        candidate.write_bytes(data)
        index = Path(d) / "index"
        git(tree, "read-tree", src["commit"], index=index)
        if out.name not in {p.name for p in patches}:
            patches.append(candidate)
        for patch in patches:
            replace = patch.name == candidate.name
            if replace:
                if git(tree, "write-tree", index=index) != git(tree, "rev-parse", "HEAD^1^{tree}"):
                    raise ValueError("the parent of HEAD does not match the queue before this patch")
                patch = candidate
            git(tree, "apply", "--cached", "--whitespace=nowarn", str(patch), index=index)
            if replace and git(tree, "write-tree", index=index) != git(tree, "rev-parse", "HEAD^{tree}"):
                raise ValueError("the patch does not reproduce HEAD")
    with out.open("xb") as f:
        f.write(data)
    print(f"The queue applies with {out}")


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pkg-toml", type=Path, default=MANIFEST)
    commands = parser.add_subparsers(required=True)
    commands.add_parser("ids").set_defaults(run=print_ids)
    prep = commands.add_parser("prepare")
    prep.add_argument("upstream", type=Path)
    prep.add_argument("dest", type=Path)
    prep.add_argument("--before")
    prep.set_defaults(run=prepare)
    save = commands.add_parser("export")
    save.add_argument("tree", type=Path)
    save.add_argument("output", type=Path)
    save.set_defaults(run=export)
    args = parser.parse_args(argv)
    try:
        pkg = tomllib.loads(args.pkg_toml.read_text(encoding="utf-8"))
        if not re.fullmatch("[0-9a-f]{40}", pkg["source"]["commit"]):
            raise ValueError("invalid commit pin")
        args.run(args, pkg["source"], source.queue(args.pkg_toml, pkg))
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as e:
        print(f"tailscale-ws-patches: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
