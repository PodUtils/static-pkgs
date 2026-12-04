# gzip

GNU gzip 1.15, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`gzip` and the names `gunzip` and `zcat` (symbolic links to `gzip`). The
build defines `GNU_STANDARD=0`: then `gzip` decompresses when its name is
`gunzip`, and writes to stdout when its name is `zcat`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.15`, or
`1.15.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `gzip-RELEASE-linux-ARCH.tar.gz` | `./bin/gzip` and the links `gunzip`, `zcat` |
| `gzip-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `gzip-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `gzip-1.15.tar.xz` and its signature
`gzip-1.15.tar.xz.sig`.

## Features

On: all options of `gzip`. Off: the shell scripts `zgrep`, `zdiff`,
`zcmp`, `zless`, `zmore`, `znew`, `zforce` and `gzexe` (not programs).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `155D3FC500C834486D1EEA677FD9FCCB000BEEEE` (Jim
Meyering; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag
`v1.15` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that
each file of the commit has the same bytes in the tarball. It runs
`configure` with `-static` and `make`, strips `gzip`, checks that it is
static and that `gzip`, `gunzip` and `zcat` round-trip 1 MB. It writes
`linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each name, a round trip of
3 MB and `gzip -t`, `gzip --version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

GNU gzip is GPL-3.0-or-later; the tarball is its source and an asset. The
binary also links musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
