"""The pkg.toml and catalog part of scripts/bump-tailscale-ws.py.

scripts/bump-tailscale-ws.py loads this file by its path (python3 -I does
not put scripts/ on sys.path). The functions change the text of
pkgs/tailscale-ws/pkg.toml and of catalog/tools.toml line by line, so that
each comment and each other value stays, and check the result with
tomllib. The self-test is scripts/bump_tailscale_ws_test.py.
"""

import json
import re
import tomllib

TOOL = "tailscale-ws"
TARBALL = "https://github.com/tailscale/tailscale/archive/refs/tags/{tag}.tar.gz"
GO_DL = "https://go.dev/dl/"


class Fault(Exception):
    pass


def bounded(version: str) -> re.Pattern:
    return re.compile(r"(?<![0-9.])" + re.escape(version) + r"(?![0-9])")


def subst(obj, swaps: list[tuple[re.Pattern, str]]):
    if isinstance(obj, str):
        for rx, new in swaps:
            obj = rx.sub(new, obj)
        return obj
    if isinstance(obj, list):
        return [subst(x, swaps) for x in obj]
    if isinstance(obj, dict):
        return {k: subst(v, swaps) for k, v in obj.items()}
    return obj


def blocks(text: str) -> list[list[str]]:
    """The lines of text, cut before each table header."""
    out: list[list[str]] = [[]]
    for line in text.splitlines(keepends=True):
        if line.startswith("["):
            out.append([])
        out[-1].append(line)
    return out


def set_key(block: list[str], name: str, value: str, where: str) -> None:
    rx = re.compile(r'^(' + re.escape(name) + r'\s*=\s*)"[^"\n]*"[ \t]*(\r?\n?)$')
    hits = [i for i, line in enumerate(block) if rx.match(line)]
    if len(hits) != 1:
        raise Fault(f"{where}: {len(hits)} lines '{name} = \"...\"', not one")
    i = hits[0]
    block[i] = rx.sub(lambda m: m.group(1) + json.dumps(value) + m.group(2), block[i])


def value_of(block: list[str], name: str) -> str | None:
    for line in block:
        m = re.match(r'^' + re.escape(name) + r'\s*=\s*"([^"\n]*)"', line)
        if m:
            return m.group(1)
    return None


def rewrite(text: str, new: dict) -> str:
    """The text of pkg.toml with the values of new: version, tag, commit,
    sha256, note, and go, go_sha256 (go is None when Go stays)."""
    old = tomllib.loads(text)
    oldv, oldgo = old["version"], go_dep(old)["version"]
    bs = blocks(text)
    source = [b for b in bs if b and b[0].strip() == "[source]"]
    gos = [b for b in bs if b and b[0].strip() == "[[dep]]" and value_of(b, "name") == "go"]
    if len(source) != 1 or len(gos) != 1:
        raise Fault("pkg.toml needs one [source] and one [[dep]] go")
    set_key(source[0], "commit", new["commit"], "[source]")
    set_key(source[0], "tarball-sha256", new["sha256"], "[source]")
    if new["go"]:
        set_key(gos[0], "tarball-sha256", new["go_sha256"], "[[dep]] go")
    out = "".join("".join(b) for b in bs)
    swaps = [(bounded(oldv), new["version"])]
    if new["go"]:
        swaps.append((bounded(oldgo), new["go"]))
    for rx, v in swaps:
        out = rx.sub(v, out)
    bs = blocks(out)
    set_key([b for b in bs if b and b[0].strip() == "[source]"][0], "note", new["note"], "[source]")
    out = "".join("".join(b) for b in bs)
    verify(old, tomllib.loads(out), new, swaps)
    return out


def go_dep(p: dict) -> dict:
    deps = [d for d in p.get("dep", []) if d.get("name") == "go"]
    if len(deps) != 1:
        raise Fault("pkg.toml needs one [[dep]] go")
    return deps[0]


def verify(old: dict, got: dict, new: dict, swaps) -> None:
    """Fail unless got is old with the versions swapped and only the
    values of new changed."""
    # Version text can also occur in an image tag or an unrelated dependency.
    # Only these fields may follow the Tailscale and Go versions.
    want = dict(old)
    for field in ("version", "summary", "licence-note"):
        if field in old:
            want[field] = subst(old[field], swaps)
    want["source"] = dict(old["source"])
    for field in ("ref", "tarball", "extra-sources"):
        if field in old["source"]:
            want["source"][field] = subst(old["source"][field], swaps)
    want["dep"] = [dict(dep) for dep in old["dep"]]
    want["source"]["commit"] = new["commit"]
    want["source"]["tarball-sha256"] = new["sha256"]
    want["source"]["note"] = new["note"]
    if new["go"]:
        go = go_dep(want)
        for field in ("version", "tarball", "signature"):
            go[field] = subst(go[field], swaps)
        go["tarball-sha256"] = new["go_sha256"]
    if got != want:
        diff = sorted(k for k in set(got) | set(want) if got.get(k) != want.get(k))
        raise Fault(f"the new pkg.toml is not the expected one (keys {diff})")
    v, tag, src, go = new["version"], f"v{new['version']}", got["source"], go_dep(got)
    checks = [
        (got["version"] == v, "version"),
        (src["ref"] == tag, "source.ref"),
        (src["tarball"] == TARBALL.format(tag=tag), "source.tarball"),
        (go["version"] == (new["go"] or go_dep(old)["version"]), "dep go version"),
        (go["tarball"] == f"{GO_DL}go{go['version']}.src.tar.gz", "dep go tarball"),
        (go["signature"] == f"{GO_DL}go{go['version']}.src.tar.gz.asc", "dep go signature"),
        (got.get("patches") == old.get("patches"), "patches"),
    ]
    bad = [label for ok, label in checks if not ok]
    if bad:
        raise Fault(f"the new pkg.toml has wrong values: {', '.join(bad)}")


def catalog_text(text: str, version: str) -> str | None:
    """The catalog with the release of the published tool tailscale-ws set
    to tailscale-ws-version; None when the tool is not published."""
    bs = blocks(text)
    tools = [b for b in bs if b and b[0].strip() == "[[tool]]" and value_of(b, "name") == TOOL]
    if len(tools) != 1:
        raise Fault(f"the catalog has {len(tools)} tools {TOOL}, not one")
    if value_of(tools[0], "state") != "published":
        return None
    set_key(tools[0], "release", f"{TOOL}-{version}", f"the catalog, tool {TOOL}")
    out = "".join("".join(b) for b in bs)
    tool = [t for t in tomllib.loads(out)["tool"] if t.get("name") == TOOL][0]
    if tool.get("release") != f"{TOOL}-{version}":
        raise Fault("the new catalog has a wrong release")
    return out
