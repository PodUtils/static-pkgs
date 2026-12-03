#!/usr/bin/env python3
"""The catalog of the tools of static-pkgs: catalog/tools.toml.

  python3 -I scripts/catalog.py check [--releases FILE]
  python3 -I scripts/catalog.py render
  python3 -I scripts/catalog.py list [STATE]
  python3 -I scripts/catalog.py --self-test

Each [[tool]] of catalog/tools.toml has:
  name       the tool, as a person asks for it (unique)
  state      published, test-build, recipe, wanted or blocked
  package    the directory pkgs/PACKAGE (published, test-build, recipe)
  release    the tag of the last release (published), NAME-VERSION[.N]
  strategy   mirror, source, nix or ppkg (how the package gets the tool)
  upstream   the URL of upstream
  asked-by   who asks for it: owner, a project of PodUtils, or an issue
  notes      free text (optional); blocked needs it (the reason)

check: the catalog is free of drift: each package of pkgs/ has a tool;
each package of a tool exists; a published tool names a release of its
package with the version of its pkg.toml (or VERSION.N); the table of
README.md between the markers is the output of render. With --releases
FILE (the JSON of GET /repos/OWNER/REPO/releases), each published release
exists, and each release of the repository is the release of a tool or
an older one of its package.
render: write the table of README.md between the markers.
list: the tools, one line each, or the tools of one state.

Exit 1 with one line for each fault, 2 for a usage error or a file that
cannot be read.
"""

import json
import re
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "catalog" / "tools.toml"
README = ROOT / "README.md"
START = "<!-- catalog:start -->"
END = "<!-- catalog:end -->"
STATES = ("published", "test-build", "recipe", "wanted", "blocked")
STRATEGIES = ("mirror", "source", "nix", "ppkg")
NAME = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._+ /-]*$")
PACKAGE = re.compile(r"^[a-z0-9][a-z0-9-]*$")
TAG = re.compile(r"^([a-z0-9][a-z0-9-]*?)-([0-9]+(?:\.[0-9]+)*)$")
URL = re.compile(r"^https://\S+$")


class Usage(Exception):
    pass


def load(path: Path = CATALOG) -> list[dict]:
    try:
        with open(path, "rb") as f:
            data = tomllib.load(f)
    except (OSError, tomllib.TOMLDecodeError) as e:
        raise Usage(f"{path}: {e}") from None
    tools = data.get("tool", [])
    if not isinstance(tools, list):
        raise Usage(f"{path}: [[tool]] must be a list of tables")
    return tools


def pkg_version(root: Path, package: str) -> str | None:
    try:
        with open(root / "pkgs" / package / "pkg.toml", "rb") as f:
            return str(tomllib.load(f).get("version", ""))
    except (OSError, tomllib.TOMLDecodeError):
        return None


def faults(tools: list[dict], root: Path, readme: str | None, releases: list[str] | None) -> list[str]:
    out = []
    seen = set()
    packages = {p.name for p in (root / "pkgs").iterdir() if (p / "pkg.toml").is_file()}
    used = set()
    for i, t in enumerate(tools):
        where = f"tool[{i}] {t.get('name', '?')!r}"
        name = t.get("name")
        if not isinstance(name, str) or not NAME.match(name):
            out.append(f"{where}: name is missing or not plain")
        elif name in seen:
            out.append(f"{where}: the name is given twice")
        seen.add(name)
        state = t.get("state")
        if state not in STATES:
            out.append(f"{where}: state must be one of {', '.join(STATES)}")
        if t.get("strategy") not in STRATEGIES:
            out.append(f"{where}: strategy must be one of {', '.join(STRATEGIES)}")
        if not isinstance(t.get("upstream"), str) or not URL.match(t["upstream"]):
            out.append(f"{where}: upstream must be an https:// URL")
        if not isinstance(t.get("asked-by"), str) or not t["asked-by"]:
            out.append(f"{where}: asked-by is missing")
        package = t.get("package")
        if state in ("published", "test-build", "recipe"):
            if not isinstance(package, str) or not PACKAGE.match(package):
                out.append(f"{where}: a {state} tool needs package")
            elif package not in packages:
                out.append(f"{where}: no package pkgs/{package}")
            else:
                used.add(package)
        elif package is not None:
            if package in packages:
                out.append(f"{where}: pkgs/{package} exists: the state is not {state}")
        if state == "blocked" and not t.get("notes"):
            out.append(f"{where}: a blocked tool needs notes with the reason")
        release = t.get("release")
        if state == "published":
            m = TAG.match(release) if isinstance(release, str) else None
            version = pkg_version(root, package) if isinstance(package, str) else None
            if not m or m.group(1) != package:
                out.append(f"{where}: release must be the tag {package}-VERSION[.N]")
            elif version is not None and not (m.group(2) == version or m.group(2).startswith(version + ".")):
                out.append(f"{where}: release {release} is not of the version {version} of pkgs/{package}")
            elif releases is not None and release not in releases:
                out.append(f"{where}: no release {release} on GitHub")
        elif release is not None:
            out.append(f"{where}: only a published tool has release")
    for p in sorted(packages - used):
        out.append(f"catalog: the package pkgs/{p} has no tool in {CATALOG.relative_to(ROOT)}")
    if releases is not None:
        names = {t.get("package") for t in tools}
        for r in releases:
            m = TAG.match(r)
            if not m or m.group(1) not in names:
                out.append(f"catalog: the release {r} is not of a package of the catalog")
    if readme is not None:
        try:
            got = readme.split(START, 1)[1].split(END, 1)[0]
        except IndexError:
            out.append(f"README.md: no markers {START} and {END}")
        else:
            if got != "\n" + table(tools) + "\n":
                out.append("README.md: the table is not the output of scripts/catalog.py render")
    return out


def table(tools: list[dict]) -> str:
    rows = ["| Tool | State | Package | Release | Strategy | Asked by |", "| --- | --- | --- | --- | --- | --- |"]
    order = {s: i for i, s in enumerate(STATES)}
    for t in sorted(tools, key=lambda t: (order.get(t.get("state"), 9), str(t.get("name")).lower())):
        pkg = t.get("package")
        pkg_cell = f"[{pkg}](pkgs/{pkg}/README.md)" if t.get("state") in ("published", "test-build", "recipe") else "-"
        rel = t.get("release")
        rel_cell = f"[`{rel}`](https://github.com/PodUtils/static-pkgs/releases/tag/{rel})" if rel else "-"
        rows.append(f"| {t.get('name')} | {t.get('state')} | {pkg_cell} | {rel_cell} | {t.get('strategy')} | {t.get('asked-by')} |")
    return "\n".join(rows)


def render(tools: list[dict], readme: str) -> str:
    if START not in readme or END not in readme:
        raise Usage(f"README.md has no markers {START} and {END}")
    head, rest = readme.split(START, 1)
    return head + START + "\n" + table(tools) + "\n" + END + rest.split(END, 1)[1]


def self_test() -> int:
    import tempfile
    faults_seen = []
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "pkgs" / "demo").mkdir(parents=True)
        (root / "pkgs" / "demo" / "pkg.toml").write_text('version = "1.2"\n')
        ok = {"name": "demo", "state": "published", "package": "demo", "release": "demo-1.2.1",
              "strategy": "source", "upstream": "https://example.org", "asked-by": "owner"}
        cases = {
            "control": ([ok], 0),
            "a package with no tool": ([], 1),
            "a wrong release": ([dict(ok, release="demo-1.3")], 1),
            "a missing package": ([ok, dict(ok, name="x", package="nothing")], 1),
            "a wanted tool with a package": ([ok, dict(ok, name="y", state="wanted", release=None)], 1),
            "a blocked tool with no reason": ([ok, {"name": "z", "state": "blocked", "strategy": "source",
                                                    "upstream": "https://example.org", "asked-by": "owner"}], 1),
            "a bad state": ([dict(ok, state="done")], 1),
        }
        for what, (tools, want) in cases.items():
            tools = [{k: v for k, v in t.items() if v is not None} for t in tools]
            got = faults(tools, root, None, None)
            if (len(got) > 0) != (want > 0):
                faults_seen.append(f"{what}: {got}")
        if faults([ok], root, None, ["demo-1.2.1", "other-1"]) == []:
            faults_seen.append("a release of no package: not found")
        readme = f"x\n{START}\nold\n{END}\ny\n"
        if faults([ok], root, render([ok], readme), None):
            faults_seen.append("render: check does not accept its own table")
    for f in faults_seen:
        print(f"catalog: self-test: {f}", file=sys.stderr)
    print(f"catalog: self-test: {len(cases) + 2} cases, {len(faults_seen)} faults")
    return 1 if faults_seen else 0


def main(argv: list[str]) -> int:
    try:
        if argv == ["--self-test"]:
            return self_test()
        if not argv:
            raise Usage("usage: catalog.py check [--releases FILE] | render | list [STATE]")
        tools = load()
        readme = README.read_text(encoding="utf-8")
        if argv[0] == "check":
            releases = None
            if argv[1:2] == ["--releases"] and len(argv) == 3:
                try:
                    releases = [r["tag_name"] for r in json.loads(Path(argv[2]).read_text()) if not r.get("draft")]
                except (OSError, ValueError, KeyError, TypeError) as e:
                    raise Usage(f"{argv[2]}: {e}") from None
            elif len(argv) != 1:
                raise Usage("usage: catalog.py check [--releases FILE]")
            out = faults(tools, ROOT, readme, releases)
            for f in out:
                print(f)
            print(f"catalog: {len(tools)} tools, {len(out)} faults")
            return 1 if out else 0
        if argv == ["render"]:
            README.write_text(render(tools, readme), encoding="utf-8")
            return 0
        if argv[0] == "list" and len(argv) <= 2:
            for t in tools:
                if len(argv) == 1 or t.get("state") == argv[1]:
                    print(f"{t.get('name')}\t{t.get('state')}\t{t.get('package', '-')}\t{t.get('release', '-')}")
            return 0
        raise Usage("usage: catalog.py check [--releases FILE] | render | list [STATE]")
    except Usage as e:
        print(f"catalog: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
