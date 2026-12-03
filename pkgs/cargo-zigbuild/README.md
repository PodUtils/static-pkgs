# cargo-zigbuild

cargo-zigbuild 0.24.1, the cargo subcommand that builds Rust crates with
zig as the linker and the C compiler (cross-compilation to each target of
zig, and a set glibc version), for a Linux host (amd64, arm64, i686,
armv7). A mirror: the recipe pins the static musl binaries of upstream by
SHA-256 (`scripts/mirror.sh`).

## Assets

For each host ARCH and release RELEASE (`0.24.1`, or `0.24.1.N` for a
rebuild):

| Asset | Member or contents |
| --- | --- |
| `cargo-zigbuild-RELEASE-linux-ARCH.tar.gz` | `./bin/cargo-zigbuild` |
| `cargo-zigbuild-UNAME_M-Linux-full` | the bare binary |
| `cargo-zigbuild-RELEASE-linux-ARCH.linked.txt` | the binary, its owner and its source asset |
| `cargo-zigbuild-RELEASE-linux-ARCH.components.txt` | the asset of upstream and the source crate, with their SHA-256 |

The source, one copy for all hosts: `cargo-zigbuild-0.24.1.crate`, the
crate of crates.io (a tar.gz of the source).

## Features

Each command of cargo-zigbuild 0.24.1: `zigbuild`, `check`, `clippy`,
`doc`, `install`, `run`, `rustc`, `test`, and `zig` (the wrapper of
`zig cc`, `zig c++`, `zig ar` that cargo calls). It reports its version
with `--version`. At run time it needs `cargo` and `zig` in `PATH`
(`pkgs/zig`).

Hosts: the GitHub release of upstream has a static musl binary for
x86_64 only; its binaries for aarch64 are of glibc. The release workflow
of upstream also publishes the binary wheels of PyPI, and each wheel for
Linux holds a static binary (`cargo_zigbuild-0.24.1.data/scripts/`): the
hosts arm64, i686 and armv7 use them. The wheel of armv7l is for ARMv7
with VFPv3; armv6 has no asset.

## Build

`build.sh` runs `scripts/mirror.sh` in `alpine:3.24.4` (pinned by digest
in `pkg.toml`). soarpkgs 55c774a has no recipe of cargo-zigbuild: the
source is the official upstream.

1. It downloads the asset of the host (a `.tar.xz` of the GitHub release,
   or a `.whl` of PyPI, a zip file) and checks its SHA-256 (`sha256.sum`
   of the GitHub release; the SHA-256 of PyPI). Upstream signs no file.
2. It checks that the binary is a static ELF, and writes the archive.
3. It downloads the crate of crates.io, checks its SHA-256 (the `cksum`
   of the index of crates.io), and checks that the tag `v0.24.1` is the
   commit of `pkg.toml`.

`check.sh` runs `scripts/mirror-check.sh`: the member, `check-static.sh`
of podcrates, `cargo-zigbuild --version`, the same in a `scratch`
container, and `scripts/pkg.py linked`. Then `--help` lists the command
`zigbuild`, and `cargo-zigbuild zig cc` runs `zig cc` of `PATH` (a
stand-in `zig` of the test) with the arguments.

## Licence

cargo-zigbuild is MIT (`LICENSE`). The crates in the binary have their
licences (the CycloneDX SBOM in each wheel lists them). The crate of
crates.io is the source asset.

The recipe is of this repository (0BSD).
