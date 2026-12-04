# unbound

Unbound 1.26.2, the validating recursive DNS resolver, fully static with
musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `unbound`, `unbound-anchor`,
`unbound-checkconf`, `unbound-control` and `unbound-host`. It links
OpenSSL 4.1.1, libevent 2.1.13, expat 2.11.0 and nghttp2 1.71.0, each
built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.26.2`, or
`1.26.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `unbound-RELEASE-linux-ARCH.tar.gz` | `./bin/unbound`, `./bin/unbound-anchor`, `./bin/unbound-checkconf`, `./bin/unbound-control`, `./bin/unbound-host` |
| `unbound-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `unbound-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (openssl, libevent, expat, nghttp2).

## Features

On: DNSSEC validation, DNS over TLS and DNS over HTTPS (nghttp2), libevent,
the subnet module (ECS), TCP Fast Open, `unbound-anchor` (expat), the
paths `/etc/unbound/unbound.conf`, `/etc/unbound/root.key` and
`/run/unbound.pid`. Off: dnscrypt (libsodium), the Python module, the
cache in Redis, ipset, systemd, the script `unbound-control-setup`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `231018690C4D903EF419146AA144323DEAACDF45` (the NLnet Labs releases signing key G2; the key comes from keyserver.ubuntu.com), the tag `release-1.26.2` of github.com/NLnetLabs/unbound at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball, but the files that the release script writes again (`aclocal.m4`, `config.guess`, `config.sub`, `configure`, `install-sh`, `ltmain.sh`, `doc/README`, `doc/*.in`). It builds each `[[dep]]` from its checked tarball, runs `configure --enable-fully-static` with each library, and `make`. It strips each program, checks that it is static, the version, nghttp2 and `unbound-checkconf`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, the version, nghttp2, `unbound-checkconf`, the start of the service of `unbound` on a local port, `unbound -V` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

Unbound is BSD-3-Clause. OpenSSL is Apache-2.0, libevent is BSD-3-Clause, expat and nghttp2 are MIT. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
