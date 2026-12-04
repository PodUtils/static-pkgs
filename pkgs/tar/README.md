# tar

GNU tar 1.35, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64),
with POSIX ACLs (libacl of acl 2.4.0, with attr 2.6.0) and extended
attributes. Each library is built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.35`, or
`1.35.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `tar-RELEASE-linux-ARCH.tar.gz` | `./bin/tar` |
| `tar-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `tar-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `tar-1.35.tar.xz` and its signature
`.sig`, and the tarballs of attr and acl with their signatures.

## Features

On: `--acls`, `--xattrs`, the formats gnu, oldgnu, posix (pax), ustar and
v7, sparse files, incremental archives, `--zstd`, `-z`, `-j`, `-J`,
`--lzma`, `--lzip`, `--lzop` and `-a`: tar runs the programs `gzip`,
`bzip2`, `xz`, `lzma`, `lzip`, `lzop` and `zstd` of `PATH` (the packages
`gzip`, `xz` and `zstd` have them). Off: SELinux contexts, the
translations (NLS), `rmt` (the remote tape server).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `325F650C4C2B6AD58807327A3602B07F55D0C732` (Sergey
Poznyakoff; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag
`v1.35` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that
each file of the commit has the same bytes in the tarball. It builds attr
and acl, runs `configure --with-posix-acls --with-xattrs` with `-static`
(`FORCE_UNSAFE_CONFIGURE=1`: the build runs as root in its container;
`sed` gives the static functions `acl_*_at` of `src/xattrs.c` the
prefix `tar_`, because acl 2.4 declares functions of the same names;
`-D` gives the functions `*xattrat` of `lib/xattr-at.c` the prefix
`tar_`, because `libacl.a` of acl 2.4 has functions of the same names),
and `make`. It strips `tar`, checks that it is static, the version, and a
round trip with `-z`, `-j`, `-J` and `--zstd`. It writes `linked.txt`
from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, round trips of the formats
posix, gnu and ustar with `--xattrs --acls`, `-z` when the host has
`gzip`, `tar --version` in a `scratch` container, and `scripts/pkg.py
linked`.

## Licence

GNU tar is GPL-3.0-or-later; acl and attr are LGPL-2.1-or-later. Their
tarballs are source assets. The binary also links musl (MIT) and the
runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static
link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
