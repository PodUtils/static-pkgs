#!/usr/bin/env python3
"""Update pkgs/tailscale-ws/pkg.toml to the latest stable tag of upstream.

  python3 -I scripts/bump-tailscale-ws.py [--pkg-toml FILE] [--catalog FILE]
      [--report FILE] [--work DIR] [--tag TAG] [--fetch-prefix URL] [--dry-run]

The scheduled publish of tailscale-ws (T-033, the owner, 2026-12-10,
"tailscale-ws automatic publish"; .github/workflows/tailscale-ws-upstream.yml)
runs this script. The steps:

1. Read the latest release of tailscale/tailscale (GET releases/latest of
   the REST API, or releases/tags/TAG with --tag). A stable tag is vX.Y.Z
   with an even Y, not a prerelease and not a draft.
2. Compare it with the version of pkg.toml. A tag that is not newer
   changes nothing (exit 10).
3. Get the commit of the tag (git ls-remote, the peeled tag), download the
   tarball of GitHub and get its SHA-256, and read the go line of go.mod.
4. When the Go version changes: get the SHA-256 of goX.Y.Z.src.tar.gz
   from https://go.dev/dl/?mode=json&include=all, download it and its
   .asc, check the SHA-256, and check the signature with gpgv and the key
   pkgs/tailscale-ws/keys/SIGNER.asc.
5. Apply each patch of pkg.toml in order to the extracted tarball
   (git apply, no fuzz, as the build does).
6. Write the new pkg.toml (version, ref, commit, tarball, tarball-sha256,
   the note of [source], the go dep), and the release of the tool in the
   catalog when the tool is published. Print the new version.

Each value is checked before a file changes, and each file changes by an
atomic rename: a fault never gives a partial pkg.toml.

GH_TOKEN (or GITHUB_TOKEN) in the environment, when set, goes to
api.github.com only. --fetch-prefix URL puts URL before each HTTP URL (a
transparent proxy for a local test); the token is then not sent.

Exit codes (stdout has one line):
  0   bumped: the new version (X.Y.Z)
  10  no new stable tag: nothing changes; stdout is the current version
  20  a patch does not apply to the new tag: "PATCH TAG"; stderr and
      --report give the file and the hunk (the output of git apply)
  21  upstream has a patch (git apply --reverse --check passes): "PATCH TAG"
  1   another fault: nothing changes
  2   a usage fault (argparse)

The self-test is scripts/bump_tailscale_ws_test.py.
"""

import argparse
import datetime
import hashlib
import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
import time
import tomllib
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PKG_TOML = ROOT / "pkgs" / "tailscale-ws" / "pkg.toml"
CATALOG = ROOT / "catalog" / "tools.toml"
API = "https://api.github.com/repos/tailscale/tailscale"
TARBALL = "https://github.com/tailscale/tailscale/archive/refs/tags/{tag}.tar.gz"
GO_JSON = "https://go.dev/dl/?mode=json&include=all"
GO_DL = "https://go.dev/dl/"
TAG = re.compile(r"^v([0-9]+)\.([0-9]+)\.([0-9]+)$")
VERSION = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
HEX40 = re.compile(r"^[0-9a-f]{40}$")
HEX64 = re.compile(r"^[0-9a-f]{64}$")
GO_LINE = re.compile(r"^go[ \t]+([0-9][^ \t\r\n]*)[ \t]*$", re.M)
TOOL = "tailscale-ws"
NEW, PATCH_FAILS, UPSTREAM_HAS = 0, 20, 21
NO_NEW = 10


class Fault(Exception):
    pass


def say(msg: str) -> None:
    print(f"bump-tailscale-ws: {msg}", file=sys.stderr)


def key(version: str) -> tuple[int, ...]:
    return tuple(int(x) for x in version.split("."))


def stable(release: dict) -> str | None:
    """The version X.Y.Z of a stable release, else None."""
    m = TAG.match(str(release.get("tag_name", "")))
    if not m or release.get("prerelease") or release.get("draft"):
        return None
    if int(m.group(2)) % 2:
        return None
    return ".".join(m.groups())


def peel(lines: str, tag: str) -> tuple[str, str | None]:
    """The commit and the tag object (None for a lightweight tag) of tag
    in the output of git ls-remote."""
    refs = {}
    for line in lines.splitlines():
        parts = line.split("\t")
        if len(parts) == 2:
            refs[parts[1]] = parts[0]
    direct, peeled = refs.get(f"refs/tags/{tag}"), refs.get(f"refs/tags/{tag}^{{}}")
    if direct is None:
        raise Fault(f"git ls-remote gives no tag {tag}")
    commit, obj = (peeled, direct) if peeled else (direct, None)
    if not HEX40.match(commit) or (obj and not HEX40.match(obj)):
        raise Fault(f"git ls-remote gives no object ID for {tag}")
    return commit, obj


def go_version(gomod: str) -> str:
    """The go line of go.mod: X.Y.Z (the build asks for this form)."""
    found = GO_LINE.findall(gomod)
    if len(found) != 1 or not VERSION.match(found[0]):
        raise Fault(f"go.mod has no single line 'go X.Y.Z' (found {found})")
    return found[0]


def go_source(entries: list, version: str) -> tuple[str, str]:
    """The file name and the SHA-256 of the source of Go version in the
    JSON of go.dev/dl."""
    for e in entries:
        if isinstance(e, dict) and e.get("version") == f"go{version}":
            if e.get("stable") is not True:
                raise Fault(f"go{version} is not a stable release of Go")
            for f in e.get("files", []):
                name = f"go{version}.src.tar.gz"
                if f.get("kind") == "source" and f.get("filename") == name:
                    sha = str(f.get("sha256", ""))
                    if not HEX64.match(sha):
                        raise Fault(f"go.dev gives no SHA-256 for {name}")
                    return name, sha
    raise Fault(f"go.dev gives no source file of go{version}")


def validsig(status: str, signer: str) -> bool:
    """A VALIDSIG of the key signer (the primary key or a subkey of it)."""
    for line in status.splitlines():
        f = line.split()
        if len(f) >= 3 and f[0] == "[GNUPG:]" and f[1] == "VALIDSIG" and signer in (f[2], f[-1]):
            return True
    return False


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
    want = subst(old, swaps)
    want["source"]["commit"] = new["commit"]
    want["source"]["tarball-sha256"] = new["sha256"]
    want["source"]["note"] = new["note"]
    if new["go"]:
        go_dep(want)["tarball-sha256"] = new["go_sha256"]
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


def note(tag: str, released: str, today: str, obj: str | None) -> str:
    kind = f"the tag object {obj}" if obj else "a lightweight tag"
    return (f"{tag} is the latest stable release of upstream on {today} (released {released}); "
            f"scripts/bump-tailscale-ws.py set the pins. The tag is {kind}: the build checks the commit, "
            "not a signature of the tag. The tarball is the archive of the tag of GitHub; the build checks "
            "that each file of the commit has the same bytes in the tarball. The vendor asset is the output "
            "of go mod vendor (each module checked against go.sum) after the patches.")


def patch_check(tree: Path, patches: list[Path]) -> tuple[int, Path | None, str]:
    """Apply each patch in order to tree. (0, None, '') when all apply;
    (20, patch, output) for a patch that does not apply; (21, patch, output)
    for a patch that upstream has (the reverse applies)."""
    env = dict(os.environ, GIT_CEILING_DIRECTORIES=str(tree.parent), LC_ALL="C")
    env.pop("GIT_DIR", None)
    env.pop("GIT_WORK_TREE", None)
    for p in patches:
        def apply(*extra):
            return subprocess.run(["git", "apply", "--whitespace=nowarn", *extra, str(p)], cwd=tree, env=env,
                                  capture_output=True, text=True, check=False)
        fwd = apply("--check")
        if fwd.returncode == 0:
            done = apply()
            if done.returncode != 0:
                return PATCH_FAILS, p, done.stderr
            continue
        if apply("--reverse", "--check").returncode == 0:
            return UPSTREAM_HAS, p, fwd.stderr
        return PATCH_FAILS, p, fwd.stderr
    return 0, None, ""


class Net:
    def __init__(self, prefix: str = ""):
        self.prefix = prefix
        self.token = "" if prefix else (os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN") or "")

    def open(self, url: str):
        headers = {"User-Agent": "static-pkgs-bump-tailscale-ws"}
        if url.startswith("https://api.github.com/"):
            headers["Accept"] = "application/vnd.github+json"
            if self.token:
                headers["Authorization"] = f"Bearer {self.token}"
        req = urllib.request.Request(self.prefix + url, headers=headers)
        for n in range(4):
            try:
                return urllib.request.urlopen(req, timeout=120)
            except urllib.error.HTTPError as e:
                if e.code < 500 or n == 3:
                    raise Fault(f"GET {url}: HTTP {e.code}") from None
            except (urllib.error.URLError, TimeoutError) as e:
                if n == 3:
                    raise Fault(f"GET {url}: {e}") from None
            time.sleep(5 * (n + 1))
        raise Fault(f"GET {url}: no answer")

    def json(self, url: str):
        with self.open(url) as r:
            try:
                return json.load(r)
            except ValueError as e:
                raise Fault(f"GET {url}: no JSON ({e})") from None

    def file(self, url: str, dest: Path) -> str:
        """Download url to dest; give its SHA-256."""
        h = hashlib.sha256()
        with self.open(url) as r, open(dest, "wb") as f:
            while chunk := r.read(1 << 20):
                h.update(chunk)
                f.write(chunk)
        return h.hexdigest()


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    r = subprocess.run(cmd, capture_output=True, text=True, check=False, **kw)
    if r.returncode != 0:
        raise Fault(f"{' '.join(cmd)}: exit {r.returncode}: {r.stderr.strip()}")
    return r


def check_signature(data: Path, sig: Path, key: Path, signer: str, work: Path) -> None:
    home = work / "gnupg"
    home.mkdir(mode=0o700, exist_ok=True)
    ring = work / "signer.gpg"
    env = dict(os.environ, GNUPGHOME=str(home))
    run(["gpg", "--batch", "--yes", "--dearmor", "--output", str(ring), str(key)], env=env)
    r = subprocess.run(["gpgv", "--status-fd", "1", "--keyring", str(ring), str(sig), str(data)],
                       capture_output=True, text=True, check=False, env=env)
    if r.returncode != 0 or not validsig(r.stdout, signer):
        raise Fault(f"the signature {sig.name} of {data.name} is not a valid signature of {signer}")
    say(f"{data.name}: the signature of {signer} passes")


def extract(tarball: Path, dest: Path) -> Path:
    dest.mkdir()
    with tarfile.open(tarball, "r:gz") as t:
        tops = {m.name.split("/", 1)[0] for m in t.getmembers()}
        if len(tops) != 1:
            raise Fault(f"the tarball has {len(tops)} top directories, not one")
        t.extractall(dest, filter="data")
    top = dest / tops.pop()
    if not top.is_dir():
        raise Fault("the top of the tarball is not a directory")
    return top


def atomic_write(pairs: list[tuple[Path, str]]) -> None:
    tmps = []
    try:
        for path, text in pairs:
            fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
            tmps.append(tmp)
            with os.fdopen(fd, "w", encoding="utf-8", newline="") as f:
                f.write(text)
                f.flush()
                os.fsync(f.fileno())
            os.chmod(tmp, path.stat().st_mode & 0o777)
        for (path, _), tmp in zip(pairs, tmps):
            os.replace(tmp, path)
    finally:
        for tmp in tmps:
            if os.path.exists(tmp):
                os.unlink(tmp)


def bump(args, net: Net, work: Path) -> int:
    pkg_path = Path(args.pkg_toml)
    text = pkg_path.read_text(encoding="utf-8")
    pkg = tomllib.loads(text)
    current = str(pkg.get("version", ""))
    if pkg.get("name") != TOOL or not VERSION.match(current):
        raise Fault(f"{pkg_path} is not the pkg.toml of {TOOL} with a version X.Y.Z")
    rel = net.json(f"{API}/releases/tags/{args.tag}" if args.tag else f"{API}/releases/latest")
    version = stable(rel)
    tag = str(rel.get("tag_name"))
    if version is None:
        say(f"the release {tag} is not a stable release (vX.Y.Z, even Y, no prerelease): no change")
        print(current)
        return NO_NEW
    if key(version) <= key(current):
        say(f"upstream {tag} is not newer than {current}: no change")
        print(current)
        return NO_NEW
    say(f"upstream {tag} is newer than {current}")
    ls = run(["git", "ls-remote", pkg["source"]["repo"], f"refs/tags/{tag}", f"refs/tags/{tag}^{{}}"]).stdout
    commit, obj = peel(ls, tag)
    say(f"{tag} is the commit {commit}")
    tarball = work / f"{tag}.tar.gz"
    sha = net.file(TARBALL.format(tag=tag), tarball)
    say(f"{TARBALL.format(tag=tag)}: SHA-256 {sha}")
    tree = extract(tarball, work / "src")
    gomod = (tree / "go.mod").read_text(encoding="utf-8")
    go_new = go_version(gomod)
    dep = go_dep(pkg)
    new = {"version": version, "commit": commit, "sha256": sha, "go": None, "go_sha256": None,
           "note": note(tag, str(rel.get("published_at", ""))[:10] or "an unknown date",
                        datetime.datetime.now(datetime.timezone.utc).date().isoformat(), obj)}
    if go_new != dep["version"]:
        say(f"go.mod of {tag} asks for go {go_new}, not {dep['version']}")
        name, go_sha = go_source(net.json(GO_JSON), go_new)
        got = net.file(GO_DL + name, work / name)
        if got != go_sha:
            raise Fault(f"{name}: SHA-256 {got}, not {go_sha} of go.dev")
        net.file(GO_DL + name + ".asc", work / f"{name}.asc")
        signer = str(dep.get("signer", ""))
        check_signature(work / name, work / f"{name}.asc", pkg_path.parent / "keys" / f"{signer}.asc", signer, work)
        new["go"], new["go_sha256"] = go_new, go_sha
    else:
        say(f"go.mod of {tag} asks for go {go_new}: the Go dep stays")
    patches = [pkg_path.resolve().parent / p for p in pkg.get("patches", [])]
    if missing := [str(p) for p in patches if not p.is_file()]:
        raise Fault(f"no patch file {', '.join(missing)}")
    code, bad, out = patch_check(tree, patches)
    if code:
        what = "upstream has the patch" if code == UPSTREAM_HAS else "the patch does not apply"
        say(f"{bad.name}: {what} on {tag}:\n{out.rstrip()}")
        if args.report:
            Path(args.report).write_text(
                f"{what.capitalize()}: `{bad.name}` on the upstream tag `{tag}` (commit `{commit}`).\n\n"
                f"Output of `git apply --check`:\n\n```\n{out.rstrip()}\n```\n\n"
                "The scheduled publish ships nothing until a session changes the patch queue "
                "(docs/maintenance.md, \"The scheduled publish of tailscale-ws\").\n", encoding="utf-8")
        print(f"{bad.name} {tag}")
        return code
    say(f"each of the {len(patches)} patches applies on {tag}")
    pairs = [(pkg_path, rewrite(text, new))]
    if args.catalog and Path(args.catalog).is_file():
        cat = catalog_text(Path(args.catalog).read_text(encoding="utf-8"), version)
        if cat is not None:
            pairs.append((Path(args.catalog), cat))
    if args.dry_run:
        say("dry run: no file changes")
    else:
        atomic_write(pairs)
        say(f"wrote {', '.join(str(p) for p, _ in pairs)}")
    print(version)
    return NEW


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="bump-tailscale-ws.py", description=__doc__.split("\n", 1)[0])
    ap.add_argument("--pkg-toml", default=str(PKG_TOML), help="the pkg.toml to update")
    ap.add_argument("--catalog", default=None, help="the catalog to update (default: catalog/tools.toml "
                    "with the default --pkg-toml, else none)")
    ap.add_argument("--report", help="write the text of an issue here on exit 20 or 21")
    ap.add_argument("--work", help="an empty directory for the downloads (default: a new temporary one)")
    ap.add_argument("--tag", help="this tag of upstream, not releases/latest")
    ap.add_argument("--fetch-prefix", default="", help="a prefix for each HTTP URL (a proxy of a test)")
    ap.add_argument("--dry-run", action="store_true", help="check all, write no file")
    args = ap.parse_args(argv)
    if args.catalog is None and Path(args.pkg_toml).resolve() == PKG_TOML:
        args.catalog = str(CATALOG)
    try:
        if args.work:
            work = Path(args.work)
            if not work.is_dir() or any(work.iterdir()):
                raise Fault(f"--work {work} is not an empty directory")
            return bump(args, Net(args.fetch_prefix), work)
        with tempfile.TemporaryDirectory(prefix="bump-tailscale-ws.") as d:
            return bump(args, Net(args.fetch_prefix), Path(d))
    except (Fault, OSError, KeyError, TypeError, tomllib.TOMLDecodeError, tarfile.TarError) as e:
        say(f"error: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
