# cargo-deny

Cargo-deny, the checker of the dependencies of a Rust project, 0.22.2, for
a Linux host (amd64, arm64). A mirror: upstream publishes a static binary
for each host, and this package pins it by SHA-256. The release of
upstream gives each asset with ASSET.sha256.

Hosts: upstream publishes a Linux binary for x86_64 and aarch64 only
(musl). It publishes no asset for the other hosts of this repository.

## Assets

| Asset | Contents |
| --- | --- |
| `cargo-deny-RELEASE-linux-ARCH.tar.gz` | `./bin/cargo-deny` |
| `cargo-deny-UNAME_M-Linux-full` | the bare binaries |
| `cargo-deny-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `cargo-deny-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `0.22.2.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `0.22.2` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`--version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

cargo-deny is MIT OR Apache-2.0. The recipe is of this repository (0BSD).
