# squashfs-tools

squashfs-tools 4.7.5, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `mksquashfs`, `unsquashfs` and the links `sqfstar` and
`sqfscat`. They link zlib 1.4, liblzma of XZ Utils 5.8.4, LZO 2.10, LZ4
1.11.1 and zstd 1.6.0, each built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.7.5`, or
`4.7.5.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `squashfs-tools-RELEASE-linux-ARCH.tar.gz` | `./bin/mksquashfs`, `./bin/unsquashfs`, `./bin/sqfstar`, `./bin/sqfscat` |
| `squashfs-tools-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `squashfs-tools-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, xz, lzo, lz4, zstd).

## Features

On: each compressor of SquashFS (gzip, xz, LZO, LZ4, zstd; gzip is the
default), extended attributes (the xattrs of the host and the options
`-xattrs-include`, `-xattrs-add`), the pseudo files, `sqfstar` (an image
from a tar archive on stdin), `sqfscat`.
Off: the legacy compressor lzma (`LZMA_SUPPORT` needs the LZMA SDK; xz
reads and writes the usual images), the manual pages.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream signs no tarball), the tag `4.7.5` of github.com/plougher/squashfs-tools at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball (but `squashfs-tools/version.mk`: git fills in its version and date at release time). It builds zlib, XZ Utils, LZO, LZ4 and zstd, runs `make` with `-static`, strips each program, checks that it is static, the version and LZO. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `-version` of each program, an image with each compressor and its files after `unsquashfs`, `sqfstar` and `sqfscat`, `mksquashfs -version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

squashfs-tools is GPL-2.0-or-later; zlib is Zlib; liblzma is 0BSD; LZO is GPL-2.0-or-later; LZ4 is BSD-2-Clause; zstd is BSD-3-Clause OR GPL-2.0-only. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
