# wireguard-tools

wireguard-tools 1.0.20260223 for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `wg`,
fully static with musl, and `wg-quick`, the bash script of upstream for
Linux.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`1.0.20260223`, or `1.0.20260223.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `wireguard-tools-RELEASE-linux-ARCH.tar.gz` | `./bin/wg`, `./bin/wg-quick` |
| `wireguard-tools-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `wireguard-tools-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `wireguard-tools-1.0.20260223.tar.xz`
(the snapshot of the tag) and its signature `.tar.asc`.

## Use

`wg` needs a kernel with WireGuard (Linux 5.6 or later). `wg-quick` needs
`bash`, `ip` (the package `iproute2`), and `resolvconf` for `DNS =` and
`nft` or `iptables` for some options.

## Scripts

`./bin/wg-quick` is the bash script of upstream (`#!/bin/bash`), the
main command to start and stop an interface. It needs bash at
`/bin/bash`: the static `bash` of this repository can supply it. It also
needs `ip` (the package `iproute2`). `scripts.txt` of this directory
lists it (T-022). It is not a bare asset: a bare asset is a binary.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
the signature of the uncompressed tar by
`AB9942E6D4A4CFC3412620A749FC7012A5DE03AE` (Jason A. Donenfeld), the tag
`v1.0.20260223` at the commit of `pkg.toml`, and that each file of the
commit has the same bytes in the tarball. It runs `make -C src wg` with
`-static`, strips `wg`, checks that it is static, that it reports the
version and makes keys. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `wg --version`, `genkey`, `pubkey` and
`genpsk`, the first line of `wg-quick`, `wg --version` in a `scratch`
container, and `scripts/pkg.py linked`.

## Licence

wireguard-tools is GPL-2.0-only; the tarball is its source and an asset.
`wg` also links musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
