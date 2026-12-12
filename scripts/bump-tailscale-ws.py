#!/usr/bin/env python3
"""Update pkgs/tailscale-ws/pkg.toml to the latest stable tag of upstream.

  python3 -I scripts/bump-tailscale-ws.py [--pkg-toml FILE] [--catalog FILE]
      [--report FILE] [--work DIR] [--tag TAG] [--fetch-prefix URL] [--dry-run]

The scheduled publish of tailscale-ws (T-033, the owner, 2026-12-10,
"tailscale-ws automatic publish"; .github/workflows/tailscale-ws-upstream.yml)
runs this script. The steps:

1. Read the newest stable version in the last 100 releases (GET releases of
   the REST API, or releases/tags/TAG with --tag). A stable tag is vX.Y.Z
   with an even Y, not a prerelease and not a draft.
2. Check the pinned tag. A tag that is not newer
   changes nothing (exit 10).
3. Get the commit of the tag (git ls-remote, the peeled tag), download the
   tarball of GitHub, compare its files with Git and read go.mod.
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
  21  possible upstream fix: "PATCH TAG". git apply --reverse --check
      passes with --exclude of each file that the patch creates (its test
      relaypatch_pN_test.go is not in upstream)
  22  the pinned tag moved or was removed: "TAG". Stop for review.
  1   another fault: nothing changes
  2   a usage fault (argparse)

Only checked values (the version X.Y.Z, the object IDs, the SHA-256
values, the date) go to a command, a URL, a file or stdout.
scripts/bump_tailscale_ws_toml.py (loaded by its path) changes the text of
pkg.toml and of the catalog. The self-test is
scripts/bump_tailscale_ws_test.py.
"""

import argparse
import datetime
import hashlib
import importlib.util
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

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
_spec = importlib.util.spec_from_file_location("bump_tailscale_ws_toml", HERE / "bump_tailscale_ws_toml.py")
T = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(T)
_spec = importlib.util.spec_from_file_location("source", HERE / "bump_tailscale_ws_source.py")
source = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(source)
Fault, TOOL, TARBALL, GO_DL = T.Fault, T.TOOL, T.TARBALL, T.GO_DL
bounded, rewrite, go_dep, catalog_text = T.bounded, T.rewrite, T.go_dep, T.catalog_text
PKG_TOML = ROOT / "pkgs" / "tailscale-ws" / "pkg.toml"
CATALOG = ROOT / "catalog" / "tools.toml"
API = "https://api.github.com/repos/tailscale/tailscale"
GO_JSON = "https://go.dev/dl/?mode=json&include=all"
# fullmatch only: "$" of re.match also matches before a final newline.
TAG = re.compile(r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")
VERSION = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+")
DATE = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}")
HEX40 = re.compile(r"[0-9a-f]{40}")
HEX64 = re.compile(r"[0-9a-f]{64}")
GO_LINE = re.compile(r"^go[ \t]+([0-9][^ \t\r\n]*)[ \t]*$", re.M)
NEW, PATCH_FAILS, UPSTREAM_HAS = 0, 20, 21
NO_NEW, MOVED = 10, 22
REPO = "https://github.com/tailscale/tailscale.git"


def say(msg: str) -> None:
    print(f"bump-tailscale-ws: {msg}", file=sys.stderr)


def key(version: str) -> tuple[int, ...]:
    return tuple(int(x) for x in version.split("."))


def stable(release: dict) -> str | None:
    """The version X.Y.Z of a stable release, else None."""
    m = TAG.fullmatch(str(release.get("tag_name", "")))
    # A value that is not exactly false (a missing field, a string) is not stable.
    if not m or release.get("prerelease") is not False or release.get("draft") is not False:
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
            if parts[1] in refs or not HEX40.fullmatch(parts[0]):
                raise Fault(f"duplicate or invalid object ID for {tag}")
            refs[parts[1]] = parts[0]
    direct, peeled = refs.get(f"refs/tags/{tag}"), refs.get(f"refs/tags/{tag}^{{}}")
    if direct is None:
        raise Fault(f"git ls-remote gives no tag {tag}")
    commit, obj = (peeled, direct) if peeled else (direct, None)
    if not HEX40.fullmatch(commit) or (obj and not HEX40.fullmatch(obj)):
        raise Fault(f"git ls-remote gives no object ID for {tag}")
    return commit, obj


def go_version(gomod: str) -> str:
    """The go line of go.mod: X.Y.Z (the build asks for this form)."""
    found = GO_LINE.findall(gomod)
    if len(found) != 1 or not VERSION.fullmatch(found[0]):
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
                    if not HEX64.fullmatch(sha):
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



def note(tag: str, released: str, today: str, obj: str | None) -> str:
    kind = f"the tag object {obj}" if obj else "a lightweight tag"
    return (f"{tag} is the latest stable release of upstream on {today} (released {released}); "
            f"scripts/bump-tailscale-ws.py set the pins. The tag is {kind}: the build checks the commit, "
            "not a signature of the tag. The tarball is the archive of the tag of GitHub; the build checks "
            "that each file of the commit has the same bytes in the tarball. The vendor asset is the output "
            "of go mod vendor (each module checked against go.sum) after the patches.")


def created(patch: str) -> tuple[list[str], int] | None:
    """The files that patch creates ("--- /dev/null" in the header of a
    file), and the count of the files of patch; None for a path that git
    quotes or that is a glob of --exclude."""
    news, count, header, null = [], 0, False, False
    for line in patch.splitlines():
        if line.startswith("diff --git "):
            count, header, null = count + 1, True, False
        elif header and line.startswith("@@"):
            header = False
        elif header and line == "--- /dev/null":
            null = True
        elif header and null and line.startswith("+++ "):
            path = line[4:]
            if not path.startswith("b/") or any(c in path for c in '"\\*?[\t'):
                return None
            news.append(path[2:])
    return news, count


def patch_check(tree: Path, patches: list[Path]) -> tuple[int, Path | None, str]:
    """Apply each patch in order to tree. (0, None, '') when all apply;
    (20, patch, output) for a patch that does not apply; (21, patch, output)
    for a possible upstream fix: the reverse applies to each file that
    the patch changes, not counting the files that the patch creates (its
    test, relaypatch_pN_test.go, is not in upstream). A patch that only
    creates files is never 21."""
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
        files = created(p.read_text(encoding="utf-8"))
        if files and len(files[0]) < files[1]:
            if apply("--reverse", "--check", *(f"--exclude={f}" for f in files[0])).returncode == 0:
                return UPSTREAM_HAS, p, fwd.stderr
        return PATCH_FAILS, p, fwd.stderr
    return 0, None, ""


class Net:
    def __init__(self, prefix: str = ""):
        self.prefix = prefix
        self.token = "" if prefix else (os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN") or "")

    def request(self, url: str) -> urllib.request.Request:
        req = urllib.request.Request(self.prefix + url, headers={"User-Agent": "static-pkgs-bump-tailscale-ws"})
        if url.startswith("https://api.github.com/"):
            req.add_header("Accept", "application/vnd.github+json")
            if self.token:
                # An unredirected header: urllib does not send it to the target of a redirect.
                req.add_unredirected_header("Authorization", f"Bearer {self.token}")
        return req

    def open(self, url: str):
        req = self.request(url)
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
        members = t.getmembers()
        tops = {m.name.split("/", 1)[0] for m in members}
        # A .git of the tarball would be the repository of each git apply in the tree.
        if any(".git" in m.name.split("/") for m in members):
            raise Fault("the tarball has a .git entry")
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
    if pkg.get("name") != TOOL or not VERSION.fullmatch(current):
        raise Fault(f"{pkg_path} is not the pkg.toml of {TOOL} with a version X.Y.Z")
    pinned = f"v{current}"
    src = pkg["source"]
    if (src["repo"] != REPO or src["ref"] != pinned or not TAG.fullmatch(pinned)
            or not HEX40.fullmatch(src["commit"]) or src["tarball"] != TARBALL.format(tag=pinned)
            or not HEX64.fullmatch(src["tarball-sha256"])):
        raise Fault("invalid source pins")
    if args.tag:
        if not TAG.fullmatch(args.tag):
            raise Fault("invalid --tag")
        rel = net.json(f"{API}/releases/tags/{args.tag}")
        if not isinstance(rel, dict) or rel.get("tag_name") != args.tag:
            raise Fault("the release does not match --tag")
        releases = [rel]
    else:
        releases = net.json(f"{API}/releases?per_page=100")
    if not isinstance(releases, list) or not releases or not all(isinstance(r, dict) for r in releases):
        raise Fault("invalid release list")
    if any(not isinstance(r.get("tag_name"), str) or type(r.get("draft")) is not bool
           or type(r.get("prerelease")) is not bool for r in releases):
        raise Fault("invalid release metadata")
    candidates = {v: r for r in releases if (v := stable(r))}
    version = max(candidates, key=key, default=current)
    tag = f"v{version}"
    refs = [ref for t in sorted({pinned, tag}) for ref in (f"refs/tags/{t}", f"refs/tags/{t}^{{}}")]
    ls = run(["git", "ls-remote", REPO, *refs]).stdout
    got = peel(ls, pinned)[0] if any(line.endswith(f"\trefs/tags/{pinned}") for line in ls.splitlines()) else None
    if got != src["commit"]:
        msg = (f"Upstream tag `{pinned}` has commit `{got or 'missing'}`. "
               f"The pin is `{src['commit']}`. Stop the release. Check the tag history before any pin change.")
        say(msg)
        if args.report:
            Path(args.report).write_text(msg + "\n", encoding="utf-8")
        print(pinned)
        return MOVED
    if key(version) <= key(current):
        say(f"the pin {pinned} matches. No newer stable tag")
        print(current)
        return NO_NEW
    rel = candidates[version]
    commit, obj = peel(ls, tag)
    say(f"{tag} is the commit {commit}")
    tarball = work / f"{tag}.tar.gz"
    sha = net.file(TARBALL.format(tag=tag), tarball)
    say(f"{TARBALL.format(tag=tag)}: SHA-256 {sha}")
    if not HEX64.fullmatch(sha):
        raise Fault("invalid archive digest")
    source.verify_archive(work, REPO, tag, commit, tarball)
    tree = extract(tarball, work / "src")
    if (tree / "VERSION.txt").read_text(encoding="utf-8").strip() != version:
        raise Fault(f"VERSION.txt does not match {tag}")
    gomod = (tree / "go.mod").read_text(encoding="utf-8")
    go_new = go_version(gomod)
    dep = go_dep(pkg)
    new = {"version": version, "commit": commit, "sha256": sha, "go": None, "go_sha256": None,
           "note": note(tag, released if DATE.fullmatch(released := str(rel.get("published_at"))[:10])
                        else "an unknown date",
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
    patches = source.queue(pkg_path, pkg)
    code, bad, out = patch_check(tree, patches)
    if code:
        what = "the reverse applies. Check for an upstream fix" if code == UPSTREAM_HAS else "the patch does not apply"
        say(f"{bad.name}: {what} on {tag}:\n{out.rstrip()}")
        if args.report:
            # The fence is longer than each run of backticks in the output.
            fence = "`" * max([3] + [len(r) + 1 for r in re.findall("`+", out)])
            Path(args.report).write_text(
                f"{what[0].upper() + what[1:]}: `{bad.name}` on the upstream tag `{tag}` (commit `{commit}`).\n\n"
                f"Patch {patches.index(bad) + 1} of {len(patches)}. "
                f"[Compare the tags](https://github.com/tailscale/tailscale/compare/{pinned}...{tag}).\n\n"
                f"Reproduce with `python3 -I scripts/bump-tailscale-ws.py --dry-run --tag {tag}`.\n\n"
                f"Output of `git apply --check`:\n\n{fence}\n{out.rstrip()}\n{fence}\n\n"
                "The scheduled publish ships nothing until a session changes the patch queue "
                "(docs/maintenance.md, \"The scheduled publish of tailscale-ws\").\n", encoding="utf-8")
        print(f"{bad.name} {tag}")
        return code
    say(f"each of the {len(patches)} patches applies on {tag}")
    pairs = [(pkg_path, rewrite(text, new))]
    if args.catalog:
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
    ap.add_argument("--report", help="write the text of an issue here on exit 20, 21 or 22")
    ap.add_argument("--work", help="an empty directory for the downloads (default: a new temporary one)")
    ap.add_argument("--tag", help="this tag of upstream, instead of the newest stable version")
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
    except (Fault, OSError, KeyError, TypeError, ValueError, subprocess.CalledProcessError, tarfile.TarError) as e:
        say(f"error: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
