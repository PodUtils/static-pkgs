# coreutils

GNU coreutils 9.12, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): one binary `coreutils` and a link to it for each program (`ls`,
`cp`, `chroot`, `sha256sum`, ... 100 or more). It links acl 2.4.0, attr
2.6.0, GMP 6.3.0 and OpenSSL 4.1.1, each built from its pinned tarball of
upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`9.12`, or
`9.12.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `coreutils-RELEASE-linux-ARCH.tar.gz` | `./bin/coreutils` and a link `./bin/PROGRAM` to it for each program |
| `coreutils-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `coreutils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `coreutils-9.12.tar.xz` and its
signature `.sig`, and the tarball of each `[[dep]]` with its signature.

## Features

On: each program of coreutils, `arch`, `hostname` and `kill` too;
`chroot`; ACLs (`ls`, `cp -a`, `mv`), extended attributes, the
capabilities of a file (`ls --color`, by the attribute), big numbers of
GMP (`expr`, `factor`), the digests of OpenSSL (`md5sum`, `sha*sum`). The
binary runs the program of its name (`--enable-single-binary=symlinks`).
Off: `stdbuf` (it needs a shared library for `LD_PRELOAD`), SELinux
(`chcon`, `runcon` have no SELinux), the translations (NLS).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball and its signature by `6C37DC12121A5006BC1DB804DF6FD971306037D9`
(Padraig Brady; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag
`v9.12` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that
each file of the commit has the same bytes in the tarball. It builds
attr, acl, GMP (`--enable-fat`, C17) and OpenSSL, runs `configure
--enable-single-binary=symlinks` with `-static`
(`FORCE_UNSAFE_CONFIGURE=1`: the build runs as root in its container),
checks that it finds GMP, ACLs and extended attributes, and runs `make`
and `make install-exec`. It strips `coreutils`, checks that it is static,
the version, `factor` of a 129-bit number and a SHA-256. It writes
`linked.txt` from the map of GNU ld.

`check.sh` runs after the build: one file and 100 or more links to it,
`check-static.sh` of podcrates, `--version` of each program, `sort`,
`tr`, `cp`, `factor`, `expr` with big numbers, `date`, `chroot --help`,
`ls --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU coreutils is GPL-3.0-or-later. acl and attr are LGPL-2.1-or-later,
GMP is LGPL-3.0-or-later OR GPL-2.0-or-later, OpenSSL is Apache-2.0
(compatible with GPL-3.0). Their tarballs are source assets. The binary
also links musl (MIT) and the runtime of GCC: the GCC Runtime Library
Exception 3.1 allows its static link with no condition on the source
(`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
