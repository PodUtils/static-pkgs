#!/usr/bin/env python3
"""The self-test of scripts/bump-tailscale-ws.py: the parts with no network.

  python3 -I scripts/bump_tailscale_ws_test.py

Each case uses a fixture in a temporary directory: the stable tags, the
peel of a tag, the go line of go.mod, the JSON of go.dev, the status of
gpgv, the rewrite of pkg.toml and of the catalog, the patch check (exit
20 and 21), and the atomic write. It needs git.
Exit 0 when each case passes, else 1.
"""

import importlib.util
import sys
import tempfile
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("bump", HERE / "bump-tailscale-ws.py")
b = importlib.util.module_from_spec(spec)
spec.loader.exec_module(b)

FAILED = []
C1, C2, T1 = "1" * 40, "2" * 40, "3" * 40
S1, S2, G1, G2 = "a" * 64, "b" * 64, "c" * 64, "d" * 64

PKG = f"""# The fixture of tailscale-ws 1.2.3 (Go 1.30.1).
name = "tailscale-ws"
version = "1.2.3"
summary = "tools 1.2.3 (Go 1.30.1)"
licence = "BSD-3-Clause"
licence-note = "Not 11.2.3, not 1.2.30, not 2.1.30.1, but 1.2.3."
patches = ["patches/0001-a.patch"]

[source]
repo = "https://github.com/tailscale/tailscale.git"
ref = "v1.2.3"
commit = "{C1}"
tarball = "https://github.com/tailscale/tailscale/archive/refs/tags/v1.2.3.tar.gz"
tarball-sha256 = "{S1}"
extra-sources = ["tailscale-ws-1.2.3-vendor.tar.xz"]
note = "v1.2.3 is old."

[build]
image = "docker.io/library/alpine:3@sha256:{S1}"

# go.mod of v1.2.3 asks for go 1.30.1.
[[dep]]
name = "go"
version = "1.30.1"
tarball = "https://go.dev/dl/go1.30.1.src.tar.gz"
tarball-sha256 = "{G1}"
signature = "https://go.dev/dl/go1.30.1.src.tar.gz.asc"
signer = "EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"
"""

CATALOG = """[[tool]]
name = "tailscale"
state = "published"
package = "tailscale"
release = "tailscale-1.2.3"

[[tool]]
name = "tailscale-ws"
state = "STATE"
package = "tailscale-ws"
RELEASE
"""


def case(name: str, got, want) -> None:
    if got != want:
        FAILED.append(name)
        print(f"FAIL {name}: got {got!r}, want {want!r}")
    else:
        print(f"ok   {name}")


def fault(name: str, fn, *args) -> None:
    try:
        fn(*args)
    except b.Fault as e:
        case(name, True, True)
        print(f"     ({e})")
    else:
        case(name, "no fault", "a fault")


def test_tags() -> None:
    case("stable even minor", b.stable({"tag_name": "v1.106.4"}), "1.106.4")
    case("odd minor is not stable", b.stable({"tag_name": "v1.107.0"}), None)
    case("prerelease", b.stable({"tag_name": "v1.106.4", "prerelease": True}), None)
    case("draft", b.stable({"tag_name": "v1.106.4", "draft": True}), None)
    case("suffix", b.stable({"tag_name": "v1.106.4-pre"}), None)
    case("order", b.key("1.108.0") > b.key("1.106.10") > b.key("1.106.9"), True)
    ls = f"{T1}\trefs/tags/v1.2.4\n{C2}\trefs/tags/v1.2.4^{{}}\n"
    case("peel annotated", b.peel(ls, "v1.2.4"), (C2, T1))
    case("peel lightweight", b.peel(f"{C2}\trefs/tags/v1.2.4\n", "v1.2.4"), (C2, None))
    fault("peel no tag", b.peel, ls, "v1.2.5")
    fault("peel bad id", b.peel, "xyz\trefs/tags/v1.2.4\n", "v1.2.4")


def test_go() -> None:
    case("go line", b.go_version("module x\n\ngo 1.27.4\n\ntoolchain go1.27.5\n"), "1.27.4")
    fault("go line X.Y", b.go_version, "module x\ngo 1.27\n")
    fault("no go line", b.go_version, "module x\n")
    entries = [{"version": "go1.30.2", "stable": True, "files": [
        {"filename": "go1.30.2.linux-amd64.tar.gz", "kind": "archive", "sha256": G1},
        {"filename": "go1.30.2.src.tar.gz", "kind": "source", "sha256": G2}]},
        {"version": "go1.31rc1", "stable": False, "files": []}]
    case("go source", b.go_source(entries, "1.30.2"), ("go1.30.2.src.tar.gz", G2))
    fault("go missing", b.go_source, entries, "1.30.3")
    fault("go unstable", b.go_source, [{"version": "go1.30.3", "stable": False, "files": []}], "1.30.3")
    signer, sub = "EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796", "0" * 40
    st = f"[GNUPG:] GOODSIG X\n[GNUPG:] VALIDSIG {sub} 2026-01-01 0 4 0 1 10 00 {signer}\n"
    case("validsig of a subkey", b.validsig(st, signer), True)
    case("validsig of another key", b.validsig(st, "F" * 40), False)
    case("no validsig", b.validsig("[GNUPG:] BADSIG X\n", signer), False)


def new(go=None, go_sha=None) -> dict:
    return {"version": "1.4.0", "commit": C2, "sha256": S2, "go": go, "go_sha256": go_sha, "note": "N 1.4.0"}


def test_rewrite() -> None:
    out = b.rewrite(PKG, new())
    p = tomllib.loads(out)
    case("version", p["version"], "1.4.0")
    case("summary", p["summary"], "tools 1.4.0 (Go 1.30.1)")
    case("source", (p["source"]["ref"], p["source"]["commit"], p["source"]["tarball-sha256"]), ("v1.4.0", C2, S2))
    case("tarball", p["source"]["tarball"], "https://github.com/tailscale/tailscale/archive/refs/tags/v1.4.0.tar.gz")
    case("extra-sources", p["source"]["extra-sources"], ["tailscale-ws-1.4.0-vendor.tar.xz"])
    case("note", p["source"]["note"], "N 1.4.0")
    case("bounded swap", p["licence-note"], "Not 11.2.3, not 1.2.30, not 2.1.30.1, but 1.4.0.")
    case("go stays", (p["dep"][0]["version"], p["dep"][0]["tarball-sha256"]), ("1.30.1", G1))
    case("comment", "# go.mod of v1.4.0 asks for go 1.30.1." in out, True)
    out = b.rewrite(PKG, new("1.30.2", G2))
    p = tomllib.loads(out)
    case("go changes", (p["dep"][0]["version"], p["dep"][0]["tarball-sha256"], p["dep"][0]["signature"]),
         ("1.30.2", G2, "https://go.dev/dl/go1.30.2.src.tar.gz.asc"))
    case("summary go", p["summary"], "tools 1.4.0 (Go 1.30.2)")
    case("no old version", (bool(b.bounded("1.2.3").search(out)), bool(b.bounded("1.30.1").search(out))),
         (False, False))
    case("the image stays", p["build"]["image"], f"docker.io/library/alpine:3@sha256:{S1}")
    fault("a commit line of another form", b.rewrite, PKG.replace(f'commit = "{C1}"', f'commit = "{C1}" # x'), new())
    fault("no go dep", b.rewrite, PKG.replace('name = "go"', 'name = "zig"'), new())
    fault("a tarball of another host", b.rewrite, PKG.replace("https://github.com/tailscale/tailscale/archive",
                                                              "https://example.org/archive"), new())
    real = HERE.parent / "pkgs" / "tailscale-ws" / "pkg.toml"
    if real.is_file():
        old = tomllib.loads(real.read_text(encoding="utf-8"))
        v = ".".join(str(int(x) + (2 if i == 1 else 0)) for i, x in enumerate(old["version"].split(".")))
        n = dict(new(), version=v)
        p = tomllib.loads(b.rewrite(real.read_text(encoding="utf-8"), n))
        case("the real pkg.toml", (p["version"], p["source"]["ref"], p["patches"]),
             (v, f"v{v}", old.get("patches")))


def test_catalog() -> None:
    pub = CATALOG.replace("STATE", "published").replace("RELEASE", 'release = "tailscale-ws-1.2.3.1"')
    out = b.catalog_text(pub, "1.4.0")
    tools = tomllib.loads(out)["tool"]
    case("catalog published", [t.get("release") for t in tools], ["tailscale-1.2.3", "tailscale-ws-1.4.0"])
    case("catalog recipe", b.catalog_text(CATALOG.replace("STATE", "recipe").replace("RELEASE", ""), "1.4.0"), None)
    fault("catalog no tool", b.catalog_text, pub.replace('"tailscale-ws"', '"other"'), "1.4.0")


def diff(old: str, new: str) -> str:
    return f"diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-{old}\n+{new}\n"


def test_patches(d: Path) -> None:
    patches = []
    for i, (o, n) in enumerate([("one", "two"), ("two", "three")]):
        patches.append(d / f"000{i}.patch")
        patches[-1].write_text(diff(o, n))
    bad = d / "bad.patch"
    bad.write_text(diff("zero", "nine"))
    for name, text, queue, want in [("stacked patches apply", "one", patches, 0),
                                    ("a patch does not apply", "one", [patches[0], bad], 20),
                                    ("upstream has the patch", "two", patches, 21)]:
        tree = Path(tempfile.mkdtemp(dir=d)) / "src"
        tree.mkdir()
        (tree / "a.txt").write_text(text + "\n")
        code, p, out = b.patch_check(tree, queue)
        case(name, (code, p.name if p else None), (want, None if want == 0 else queue[-1 if want == 20 else 0].name))
        if want == 20:
            case("the output names the file", "a.txt" in out, True)
        if want == 0:
            case("the queue is applied", (tree / "a.txt").read_text(), "three\n")


def test_write(d: Path) -> None:
    a, c = d / "a.toml", d / "c.toml"
    a.write_text("old a\n")
    c.write_text("old c\n")
    b.atomic_write([(a, "new a\n"), (c, "new c\n")])
    case("atomic write", (a.read_text(), c.read_text(), sorted(x.name for x in d.iterdir())),
         ("new a\n", "new c\n", ["a.toml", "c.toml"]))
    (d / "w").mkdir()
    (d / "w" / "x").write_text("x")
    case("a work directory that is not empty", b.main(["--pkg-toml", str(a), "--work", str(d / "w")]), 1)


def main() -> int:
    test_tags()
    test_go()
    test_rewrite()
    test_catalog()
    with tempfile.TemporaryDirectory() as d:
        (Path(d) / "p").mkdir()
        (Path(d) / "w").mkdir()
        test_patches(Path(d) / "p")
        test_write(Path(d) / "w")
    print(f"bump_tailscale_ws_test: {len(FAILED)} failures")
    return 1 if FAILED else 0


if __name__ == "__main__":
    sys.exit(main())
