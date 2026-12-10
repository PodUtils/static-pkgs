#!/usr/bin/env python3
"""Read and check the file pkgs/NAME/pkg.toml of a package.

  python3 -I scripts/pkg.py check [PKGDIR...]
  python3 -I scripts/pkg.py get PKGDIR KEY
  python3 -I scripts/pkg.py release PKGDIR RELEASE
  python3 -I scripts/pkg.py matrix PKGDIR
  python3 -I scripts/pkg.py env PKGDIR RELEASE ARCH
  python3 -I scripts/pkg.py sources PKGDIR
  python3 -I scripts/pkg.py linked PKGDIR LINKED SOURCEDIR
  python3 -I scripts/pkg.py host HOST FIELD
  python3 -I scripts/pkg.py platforms PKGDIR
  python3 -I scripts/pkg.py image-hosts PKGDIR
  python3 -I scripts/pkg.py publishable PKGDIR

check: the rules of each pkg.toml (all of pkgs/ when no PKGDIR is given).
get: one value; KEY is a dotted path (build.image). A list gives one line
for each item.
release: RELEASE is VERSION or VERSION.N (a rebuild, N >= 1) of the
package; print the tag NAME-RELEASE.
matrix: the JSON of the hosts for a matrix of GitHub Actions.
env: the lines KEY=VALUE (a file of `docker run --env-file`, and shell
words: each value has only safe characters) that scripts/build.sh gives to
the container: PKG_NAME, PKG_VERSION, PKG_RELEASE, PKG_ARCH, PKG_TARGETS,
PKG_PATCHES (the files of `patches`, comma-separated, in order),
PKG_SOURCE_REPO, PKG_SOURCE_REF, PKG_SOURCE_COMMIT, PKG_SOURCE_TARBALL,
PKG_SOURCE_TARBALL_SHA256, PKG_SOURCE_SUMS, PKG_SOURCE_SIGNATURE and
PKG_SOURCE_SIGNER when [source] has them (with sums, the signature signs
the file of SHA-256 lines at the URL sums, and that file gives the
SHA-256 of the tarball), and for each [[dep]] DEP_NAME_VERSION, DEP_NAME_ASSET
(its source asset), and DEP_NAME_REPO, DEP_NAME_REF, DEP_NAME_COMMIT (a git
dep) or DEP_NAME_TARBALL, DEP_NAME_TARBALL_SHA256 (a tarball dep), and
DEP_NAME_SIGNATURE, DEP_NAME_SIGNER when the dep has them.
With [mirror] (an official static release of upstream), env also gives
PKG_MIRROR_URL and PKG_MIRROR_SHA256 (the asset of ARCH) and
PKG_MIRROR_BINARIES (mirror.binaries, comma-separated) and
PKG_MIRROR_MULTICALL (1 when mirror.multicall is true, else empty) and
PKG_MIRROR_EXTRA (mirror.extra, comma-separated SRC:DEST) and
PKG_MIRROR_UNWRAP (mirror.unwrap, comma-separated).
host: one field of the host HOST: runner, platform (of docker), uname
(the names of `uname -m` in its container), bare (the `uname -m` of its
bare assets) or emulate (the qemu-user target on an amd64 runner).
platforms: the platforms of docker of the hosts with an image, comma-separated.
image-hosts: the hosts with an image: each host but a Windows pseudo-host.
publishable: exit 1 when pkg.toml has moved-to (OWNER/REPO, the project
that now makes the releases of the tool): release.yml makes no new
release of it; a dry run is still possible.
env also gives PKG_UNAME_M: the names of `uname -m` of the container,
comma-separated, and PKG_CROSS: 1 when ARCH is in build.cross (the
container is of amd64 and PKG_UNAME_M is of amd64), else empty.
sources: one line PART<TAB>ASSET for each source asset of a release.
linked: check the file LINKED (NAME-RELEASE-linux-ARCH.linked.txt of the
build: one line FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE for each
input file of the static link; OWNER is the name of the package, dep:NAME
or apk:NAME). Each file with a copyleft licence must name a source asset
of SOURCEDIR, or match an [[exception]] of pkg.toml.

Exit 1 with one line for each fault, 2 for a usage error or a file that
cannot be read.
"""

import json
import re
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Each host: the runner of its job, the platform of docker, the names that
# `uname -m` gives in its container, the `uname -m` of its bare assets,
# and the qemu-user target that runs it on an amd64 runner (none: native).
# The image of Alpine has no loongarch64: that host needs zig (T-014).
HOSTS = {
    "amd64": ("ubuntu-24.04", "linux/amd64", "x86_64", "x86_64", ""),
    "arm64": ("ubuntu-24.04-arm", "linux/arm64", "aarch64", "aarch64", ""),
    "i686": ("ubuntu-24.04", "linux/386", "i686 i386 x86_64", "i686", ""),
    "armv7": ("ubuntu-24.04", "linux/arm/v7", "armv7l armv8l", "armv7l", "arm"),
    "armv6": ("ubuntu-24.04", "linux/arm/v6", "armv6l armv7l armv8l", "armv6l", "arm"),
    "riscv64": ("ubuntu-24.04", "linux/riscv64", "riscv64", "riscv64", "riscv64"),
    "ppc64le": ("ubuntu-24.04", "linux/ppc64le", "ppc64le", "ppc64le", "ppc64le"),
    "s390x": ("ubuntu-24.04", "linux/s390x", "s390x", "s390x", "s390x"),
    # The Alpine image has no loongarch64: scripts/rootfs.sh imports the
    # minirootfs of the same release.
    "loongarch64": ("ubuntu-24.04", "linux/loong64", "loongarch64", "loongarch64", "loongarch64"),
    # A Windows pseudo-host (T-033), built in the container of amd64: no bare asset, no image.
    "windows-amd64": ("ubuntu-24.04", "linux/amd64", "x86_64", "", ""),
}
NAME = re.compile(r"^[a-z0-9][a-z0-9-]*$")
VERSION = re.compile(r"^[0-9]+(\.[0-9]+)*$")
COMMIT = re.compile(r"^[0-9a-f]{40}$")
REPO = re.compile(r"^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$")
NAME_FILE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._+-]*$")
IMAGE = re.compile(r"^[a-z0-9.-]+(/[a-z0-9._-]+)+:[A-Za-z0-9._-]+@sha256:[0-9a-f]{64}$")
# The characters of a value that goes into a shell line or an asset name.
SAFE = re.compile(r"^[A-Za-z0-9._,:/@+-]*$")
# The optional keys of [source] for a release tarball of upstream.
SOURCE_EXTRA = ("tarball", "tarball-sha256", "sums", "signature", "signer")
SHA256 = re.compile(r"^[0-9a-f]{64}$")
EXTRA = re.compile(r"^(?!/)(?!.*\.\.)[A-Za-z0-9._/+-]+:(?!/)(?!bin/)(?!.*\.\.)[A-Za-z0-9._/+-]+$")
PATCH = re.compile(r"^patches/[A-Za-z0-9][A-Za-z0-9._+-]*\.patch$")
BARE = re.compile(r"^[A-Za-z0-9._+*?\[\]-]+$")
FPR = re.compile(r"^[0-9A-F]{40}$")
URL = re.compile(r"^https://\S+$")
DEP_KEYS = ("version", "repo", "ref", "commit", "tarball", "tarball-sha256", "signature", "signer")
# A licence that asks for the source of a static link.
COPYLEFT = re.compile(r"(^|[^A-Za-z])(A?GPL|LGPL|MPL|EPL|EUPL|CDDL|OSL|CC-BY-SA)", re.IGNORECASE)


class Usage(Exception):
    pass


def load(pkgdir: Path) -> dict:
    try:
        with open(pkgdir / "pkg.toml", "rb") as f:
            return tomllib.load(f)
    except (OSError, tomllib.TOMLDecodeError) as e:
        raise Usage(f"{pkgdir / 'pkg.toml'}: {e}") from e


def faults(pkgdir: Path) -> list[str]:
    p = load(pkgdir)
    where = pkgdir / "pkg.toml"
    out = []

    def need(table: dict, key: str, rule: re.Pattern | None, label: str) -> None:
        value = table.get(key)
        if not isinstance(value, str) or not value:
            out.append(f"{where}: {label}{key} is missing")
        elif rule is not None and not rule.match(value):
            out.append(f"{where}: {label}{key} = {value!r} has not the form {rule.pattern}")

    def signed(table: dict, label: str) -> None:
        # A signer with no signature: the signature is in a signed tag.
        if "signature" in table or "signer" in table:
            if "signature" in table:
                need(table, "signature", URL, label)
            need(table, "signer", FPR, label)
            signer = str(table.get("signer", ""))
            if FPR.match(signer) and not (pkgdir / "keys" / f"{signer}.asc").is_file():
                out.append(f"{where}: no key keys/{signer}.asc for {label}signer")

    need(p, "name", NAME, "")
    if p.get("name") != pkgdir.name:
        out.append(f"{where}: name {p.get('name')!r} is not the name of the directory {pkgdir.name!r}")
    need(p, "version", VERSION, "")
    need(p, "summary", None, "")
    need(p, "licence", None, "")
    hosts = p.get("hosts")
    if not isinstance(hosts, list) or not hosts or not set(hosts) <= set(HOSTS) or len(set(hosts)) != len(hosts):
        out.append(f"{where}: hosts must be a list of distinct items of {sorted(HOSTS)}")
    elif all(h.startswith("windows-") for h in hosts):
        out.append(f"{where}: hosts must have a host with an image (not only a Windows pseudo-host)")
    if "moved-to" in p and not (isinstance(p["moved-to"], str) and REPO.match(p["moved-to"])):
        out.append(f"{where}: moved-to must be OWNER/REPO")
    # The feature set: the last word of the name of each bare asset.
    if "set" in p and not (isinstance(p["set"], str) and NAME.match(p["set"])):
        out.append(f"{where}: set must be a word of a-z, 0-9 and -")
    targets = p.get("targets", [])
    if not isinstance(targets, list) or not all(isinstance(t, str) and SAFE.match(t) and "," not in t for t in targets):
        out.append(f"{where}: targets must be a list of plain words")
    # Each patch: a file patches/NAME.patch of the package, applied in the
    # order of the list, and a source asset of the release.
    patches = p.get("patches", [])
    if not isinstance(patches, list) or not all(isinstance(f, str) and PATCH.match(f) for f in patches):
        out.append(f"{where}: patches must be a list of files patches/NAME.patch")
    else:
        for f in patches:
            if not (pkgdir / f).is_file():
                out.append(f"{where}: no patch file {f}")
        if len({basename(f) for f in patches}) != len(patches):
            out.append(f"{where}: a patch is given twice")
    source = p.get("source")
    if not isinstance(source, dict):
        out.append(f"{where}: [source] is missing")
    else:
        # A git tag at its commit, or (the owner, 2026-12-03, "Sources with
        # no tag") a tarball alone, pinned by its SHA-256 and the version.
        if any(k in source for k in ("repo", "ref", "commit")) or "tarball" not in source:
            need(source, "repo", re.compile(r"^https://\S+$"), "source.")
            need(source, "ref", None, "source.")
            need(source, "commit", COMMIT, "source.")
        if "tarball" in source:
            need(source, "tarball", re.compile(r"^https://\S+$"), "source.")
            need(source, "tarball-sha256", SHA256, "source.")
        signed(source, "source.")
        if "sums" in source:
            need(source, "sums", URL, "source.")
            if "tarball" not in source or "signature" not in source:
                out.append(f"{where}: source.sums needs source.tarball and source.signature")
        extra = source.get("extra-sources", [])
        if not isinstance(extra, list) or not all(isinstance(e, str) and NAME_FILE.match(e) for e in extra):
            out.append(f"{where}: source.extra-sources must be a list of file names")
    build = p.get("build")
    if not isinstance(build, dict):
        out.append(f"{where}: [build] is missing")
    else:
        need(build, "image", IMAGE, "build.")
        need(build, "script", None, "build.")
        need(build, "check", None, "build.")
        for key in ("script", "check"):
            if key in build and not (pkgdir / str(build[key])).is_file():
                out.append(f"{where}: build.{key} {build[key]!r} is not a file of {pkgdir}")
        # cross: the foreign hosts that build in the container of amd64
        # with a cross compiler (scripts/build.sh), not under qemu-user.
        cross = build.get("cross", [])
        if not isinstance(cross, list) or not all(isinstance(h, str) and isinstance(hosts, list) and h in hosts and HOSTS[h][4]
                                                  for h in cross):
            out.append(f"{where}: build.cross must be a list of hosts of hosts with a qemu-user target")
    seen = set()
    for i, dep in enumerate(p.get("dep", [])):
        label = f"dep[{i}]."
        need(dep, "name", NAME, label)
        need(dep, "version", VERSION, label)
        if "tarball" in dep:
            need(dep, "tarball", URL, label)
            need(dep, "tarball-sha256", SHA256, label)
            if any(k in dep for k in ("repo", "ref", "commit")):
                out.append(f"{where}: {label} has a tarball and a git source: give one")
        else:
            need(dep, "repo", URL, label)
            need(dep, "ref", None, label)
            need(dep, "commit", COMMIT, label)
        signed(dep, label)
        need(dep, "licence", None, label)
        if dep.get("name") in seen:
            out.append(f"{where}: dep {dep.get('name')!r} is given twice")
        seen.add(dep.get("name"))
    # A mirror: the static binaries of an official release of upstream.
    if "mirror" in p:
        m = p["mirror"]
        bins = m.get("binaries") if isinstance(m, dict) else None
        if not isinstance(bins, list) or not bins or not all(isinstance(b, str) and NAME_FILE.match(b) for b in bins):
            out.append(f"{where}: mirror.binaries must be a list of file names")
        args = m.get("version-args", ["--version"]) if isinstance(m, dict) else []
        if not isinstance(args, list) or not all(isinstance(a, str) and SAFE.match(a) for a in args):
            out.append(f"{where}: mirror.version-args must be a list of plain words")
        text = m.get("version-text", p.get("version", "")) if isinstance(m, dict) else ""
        if not isinstance(text, str) or not text or not SAFE.match(text):
            out.append(f"{where}: mirror.version-text must be a plain word")
        # A multi-call binary: the first binary is the file of the asset,
        # each other binary a symbolic link to it (scripts/mirror.sh).
        if isinstance(m, dict) and not isinstance(m.get("multicall", False), bool):
            out.append(f"{where}: mirror.multicall must be true or false")
        # A wrapper of upstream that unpacks the program at each start: the
        # words that write the program to a file (scripts/mirror.sh).
        uw = m.get("unwrap", []) if isinstance(m, dict) else []
        if not isinstance(uw, list) or not all(isinstance(a, str) and SAFE.match(a) for a in uw):
            out.append(f"{where}: mirror.unwrap must be a list of plain words")
        # The binaries that report mirror.version-text (default: each one).
        vc = m.get("version-check", bins) if isinstance(m, dict) else []
        if not isinstance(vc, list) or not vc or not isinstance(bins, list) or not set(vc) <= set(bins):
            out.append(f"{where}: mirror.version-check must be a list of binaries of mirror.binaries")
        # More files of the asset: SRC:DEST, SRC a path in the top
        # directory of the asset, DEST a path in the archive (not bin/).
        extra = m.get("extra", []) if isinstance(m, dict) else []
        if not isinstance(extra, list) or not all(isinstance(e, str) and EXTRA.match(e) for e in extra):
            out.append(f"{where}: mirror.extra must be a list of SRC:DEST (relative paths, DEST not in bin/)")
        assets = m.get("asset", []) if isinstance(m, dict) else []
        got = []
        for i, a in enumerate(assets if isinstance(assets, list) else []):
            need(a, "host", None, f"mirror.asset[{i}].")
            need(a, "url", URL, f"mirror.asset[{i}].")
            need(a, "sha256", SHA256, f"mirror.asset[{i}].")
            got.append(a.get("host"))
        if isinstance(hosts, list) and sorted(got) != sorted(hosts):
            out.append(f"{where}: mirror.asset must give each host of hosts once, not {got}")
    for i, exc in enumerate(p.get("exception", [])):
        own = re.escape(str(p.get("name", "")))
        need(exc, "owner", re.compile(rf"^({own}|dep:[a-z0-9-]+|apk:[A-Za-z0-9._+-]+)$"), f"exception[{i}].")
        need(exc, "reason", None, f"exception[{i}].")
    # bare: the patterns (sh case) of the programs with a bare asset; the
    # default is each program. A release of GitHub holds at most 1000
    # assets: a variant package gives the bare assets of the others.
    bare = p.get("bare", ["*"])
    if not isinstance(bare, list) or not bare or not all(isinstance(b, str) and BARE.match(b) for b in bare):
        out.append(f"{where}: bare must be a list of patterns of A-Z a-z 0-9 . _ + - [ ] * ?")
    if "bare" in p and not (isinstance(p.get("bare-note"), str) and p["bare-note"]):
        out.append(f"{where}: bare needs bare-note: where the other bare assets are")
    # variant-of: the same build as the package BASE, with another name.
    base = p.get("variant-of")
    if base is not None:
        if not (isinstance(base, str) and NAME.match(base) and (pkgdir.parent / base / "pkg.toml").is_file()):
            out.append(f"{where}: variant-of {base!r} is not a package")
        else:
            b = load(pkgdir.parent / base)
            for key in ("version", "hosts", "targets", "patches", "source", "build", "dep", "exception"):
                if p.get(key) != b.get(key) and key != "build":
                    out.append(f"{where}: {key} is not {key} of {base}")
            if p.get("build", {}).get("image") != b.get("build", {}).get("image"):
                out.append(f"{where}: build.image is not build.image of {base}")
    # Each value that goes to the shell of the container.
    for key, value in flat(p):
        if not SAFE.match(value):
            out.append(f"{where}: the value of {key} has a character that is not safe in a shell word")
    return out


def flat(p: dict) -> list[tuple[str, str]]:
    """The values of the package that the container gets."""
    pairs = [("PKG_NAME", p.get("name", "")), ("PKG_VERSION", p.get("version", "")),
             ("PKG_TARGETS", ",".join(p.get("targets", []))),
             ("PKG_PATCHES", ",".join(p.get("patches", [])))]
    source = p.get("source", {})
    for key in ("repo", "ref", "commit"):
        pairs.append((f"PKG_SOURCE_{key.upper()}", str(source.get(key, ""))))
    for key in SOURCE_EXTRA:
        if key in source:
            pairs.append((f"PKG_SOURCE_{key.upper().replace('-', '_')}", str(source[key])))
    for dep in p.get("dep", []):
        prefix = "DEP_" + str(dep.get("name", "")).upper().replace("-", "_")
        for key in DEP_KEYS:
            if key in dep:
                pairs.append((f"{prefix}_{key.upper().replace('-', '_')}", str(dep[key])))
        pairs.append((f"{prefix}_ASSET", dep_asset(dep)))
    return pairs


def basename(url: str) -> str:
    return url.rstrip("/").rsplit("/", 1)[-1]


def dep_asset(dep: dict) -> str:
    """The source asset of a dep: the tarball of upstream, or a git archive."""
    if "tarball" in dep:
        return basename(str(dep["tarball"]))
    return f"{dep.get('name', '')}-{dep.get('version', '')}.tar.xz"


def sources(p: dict) -> list[tuple[str, str]]:
    """Each source asset of a release, with its part."""
    out = []
    source = p["source"]
    if "tarball" in source:
        out.append((p["name"], basename(source["tarball"])))
    else:
        out.append((p["name"], f"{p['name']}-{p['version']}.tar.xz"))
    if "sums" in source:
        out.append((p["name"], basename(source["sums"])))
    if "signature" in source:
        out.append((p["name"], basename(source["signature"])))
    out += [(p["name"], e) for e in source.get("extra-sources", [])]
    out += [(p["name"], basename(f)) for f in p.get("patches", [])]
    for dep in p.get("dep", []):
        out.append((dep["name"], dep_asset(dep)))
        if "signature" in dep:
            out.append((dep["name"], basename(dep["signature"])))
    return out


def copyleft(licence: str) -> bool:
    """True when the licence asks for the source. An expression with OR is
    free of it when one alternative is; an expression with parentheses, or
    no licence, counts as copyleft."""
    licence = licence.strip()
    if not licence or licence in ("-", "unknown") or "(" in licence:
        return not licence or licence in ("-", "unknown") or bool(COPYLEFT.search(licence))
    return all(COPYLEFT.search(alt) for alt in re.split(r"\s+OR\s+", licence))


def linked(p: dict, path: Path, sourcedir: Path) -> list[str]:
    """The faults of the list of the inputs of a static link."""
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeDecodeError) as e:
        raise Usage(f"{path}: {e}") from e
    deps = {d["name"]: d for d in p.get("dep", [])}
    declared = {asset for _, asset in sources(p)}
    exceptions = {e["owner"]: e["reason"] for e in p.get("exception", [])}
    out, rows = [], 0
    for n, line in enumerate(lines, 1):
        if not line or line.startswith("#"):
            continue
        rows += 1
        cols = line.split("\t")
        if len(cols) != 5:
            out.append(f"{path}:{n}: not 5 fields")
            continue
        file, owner, _, licence, source = cols
        if owner == p["name"]:
            licence = p["licence"]
        elif owner.startswith("dep:") and owner[4:] in deps:
            licence = deps[owner[4:]]["licence"]
        elif not owner.startswith("apk:"):
            out.append(f"{path}:{n}: {file}: no known owner ({owner})")
            continue
        if source != "-" and (source not in declared or not (sourcedir / source).is_file()):
            out.append(f"{path}:{n}: {file}: the source {source} is not a source asset in {sourcedir}")
        elif source == "-" and copyleft(licence) and owner not in exceptions:
            out.append(f"{path}:{n}: {file} ({owner}, {licence}) is copyleft and has no source asset")
    if rows == 0:
        out.append(f"{path}: no input of the link")
    return out


def release(p: dict, value: str) -> str:
    version = p["version"]
    if value != version:
        rest = value.removeprefix(version + ".")
        if rest == value or not re.fullmatch(r"[1-9][0-9]*", rest):
            raise Usage(f"release {value!r} is not {version} or {version}.N with N >= 1")
    return f"{p['name']}-{value}"


def get(p: dict, key: str) -> list[str]:
    value = p
    for part in key.split("."):
        if not isinstance(value, dict) or part not in value:
            raise Usage(f"no key {key}")
        value = value[part]
    if isinstance(value, list):
        return [str(v) for v in value]
    if isinstance(value, dict):
        raise Usage(f"{key} is a table")
    return [str(value)]


def main(argv: list[str]) -> int:
    if not argv:
        raise Usage(__doc__.strip().splitlines()[2])
    cmd, args = argv[0], argv[1:]
    if cmd == "check":
        pkgs = ROOT / "pkgs"
        dirs = [Path(a) for a in args] or sorted(d for d in pkgs.glob("*") if d.is_dir())
        found = []
        for d in dirs:
            found += faults(d)
        for fault in found:
            print(fault)
        print(f"pkg: {len(dirs)} packages, {len(found)} faults")
        return 1 if found else 0
    if cmd == "host" and len(args) == 2:
        # host HOST FIELD: runner, platform, uname, bare, emulate.
        fields = ("runner", "platform", "uname", "bare", "emulate")
        if args[0] not in HOSTS or args[1] not in fields:
            raise Usage(f"host HOST FIELD: HOST of {sorted(HOSTS)}, FIELD of {fields}")
        print(HOSTS[args[0]][fields.index(args[1])])
        return 0
    if not args:
        raise Usage(f"{cmd}: no PKGDIR")
    pkgdir = Path(args[0])
    bad = faults(pkgdir)
    if bad:
        for fault in bad:
            print(fault, file=sys.stderr)
        return 1
    p = load(pkgdir)
    if cmd == "get" and len(args) == 2:
        print("\n".join(get(p, args[1])))
    elif cmd == "release" and len(args) == 2:
        print(release(p, args[1]))
    elif cmd == "matrix" and len(args) == 1:
        print(json.dumps({"include": [{"arch": h, "runner": HOSTS[h][0], "platform": HOSTS[h][1],
                                       "emulate": HOSTS[h][4]} for h in p["hosts"]]}))
    elif cmd == "env" and len(args) == 3:
        release(p, args[1])
        if args[2] not in p["hosts"]:
            raise Usage(f"arch {args[2]!r} is not a host of {p['name']}: {p['hosts']}")
        cross = args[2] in p["build"].get("cross", [])
        pairs = flat(p) + [("PKG_RELEASE", args[1]), ("PKG_ARCH", args[2]), ("PKG_CROSS", "1" if cross else ""),
                           ("PKG_UNAME_M", HOSTS["amd64" if cross else args[2]][2].replace(" ", ","))]
        if "mirror" in p:
            a = next(a for a in p["mirror"]["asset"] if a["host"] == args[2])
            pairs += [("PKG_MIRROR_URL", a["url"]), ("PKG_MIRROR_SHA256", a["sha256"]),
                      ("PKG_MIRROR_BINARIES", ",".join(p["mirror"]["binaries"])),
                      ("PKG_MIRROR_MULTICALL", "1" if p["mirror"].get("multicall") else ""),
                      ("PKG_MIRROR_EXTRA", ",".join(p["mirror"].get("extra", []))),
                      ("PKG_MIRROR_UNWRAP", ",".join(p["mirror"].get("unwrap", [])))]
        for key, value in pairs:
            if not SAFE.match(value):
                raise Usage(f"the value of {key} is not safe in a shell word")
            print(f"{key}={value}")
    elif cmd == "publishable" and len(args) == 1:
        if "moved-to" in p:
            print(f"pkg: {p['name']} moved to {p['moved-to']}: no new release here", file=sys.stderr)
            return 1
    elif cmd == "platforms" and len(args) == 1:
        print(",".join(HOSTS[h][1] for h in p["hosts"] if not h.startswith("windows-")))
    elif cmd == "image-hosts" and len(args) == 1:
        print("\n".join(h for h in p["hosts"] if not h.startswith("windows-")))
    elif cmd == "sources" and len(args) == 1:
        for part, asset in sources(p):
            print(f"{part}\t{asset}")
    elif cmd == "linked" and len(args) == 3:
        found = linked(p, Path(args[1]), Path(args[2]))
        for fault in found:
            print(fault)
        print(f"pkg: {args[1]}: {len(found)} faults")
        return 1 if found else 0
    else:
        raise Usage(f"unknown command or arguments: {' '.join(argv)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Usage as e:
        print(f"pkg: {e}", file=sys.stderr)
        sys.exit(2)
