# nftables

nftables 1.1.7 (`nft`), fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links libnftnl 1.3.2, libmnl 1.0.5, jansson 2.15.1, libedit
and ncurses 6.6, each built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.1.7`, or
`1.1.7.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `nftables-RELEASE-linux-ARCH.tar.gz` | `./bin/nft` |
| `nftables-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `nftables-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (libmnl, libnftnl, jansson, ncurses, libedit).

## Features

On: each statement and expression of nftables, JSON input and output
(`-j`, jansson), the interactive mode (`-i`, libedit), mini-gmp, the
ruleset of `/etc/nftables.conf` with `-f`. Off: the Python binding, the
manual pages, xtables (the translation of iptables rules).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `8C5F7146A1757A65E2422A94D70D1A666ACF2B21` (the Netfilter Core Team key of the current releases; the key comes from keyserver.ubuntu.com), the tag `v1.1.7` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds each `[[dep]]` from its checked tarball, runs `configure --with-json --with-cli=editline --with-mini-gmp --disable-shared` and `make` with `-all-static`, strips `nft`, checks that it is static, the version, JSON, libedit and `nft -c` on a ruleset. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version`, `-V` (JSON, libedit), `nft -c` on a ruleset (skipped when the host gives no netlink), `nft --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

nftables is GPL-2.0-only; libnftnl is GPL-2.0-or-later, libmnl is LGPL-2.1-or-later, jansson is MIT, libedit is BSD-3-Clause, ncurses is an MIT-style licence. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
