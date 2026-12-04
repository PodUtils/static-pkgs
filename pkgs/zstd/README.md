# zstd

Zstandard 1.6.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `zstd` and the names `zstdmt`, `unzstd` and `zstdcat` (symbolic
links to `zstd`). It links zlib 1.4, liblzma of xz 5.8.4 and the library
of lz4 1.11.1, each built from its pinned tarball of upstream: `zstd`
reads and writes the formats gzip, xz, lzma and lz4 too.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.6.0`, or
`1.6.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `zstd-RELEASE-linux-ARCH.tar.gz` | `./bin/zstd` and the links `zstdmt`, `unzstd`, `zstdcat` |
| `zstd-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `zstd-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `zstd-1.6.0.tar.gz` and its signature
`.sig`, `zlib-1.4.tar.xz` and its signature `.asc`, `xz-5.8.4.tar.xz` and
its signature `.sig`, and `lz4-1.11.1.tar.gz`.

## Features

On: threads (`-T`, `zstdmt`), long mode, dictionaries, the formats
gzip (zlib), xz and lzma (liblzma) and lz4. Off: the scripts `zstdgrep`
and `zstdless`, and `pzstd` (C++, in `contrib/`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `4EF4AC63455FC9F4545D9B7DEF8FE99528B52FFD` (the
Zstandard Release Signing Key), the tag `v1.6.0` at the commit of
`pkg.toml`, and that each file of the commit has the same bytes in the
tarball. It builds zlib, liblzma and lz4 from their checked tarballs, then
`make -C programs zstd-release` with `HAVE_ZLIB`, `HAVE_LZMA`, `HAVE_LZ4`
and `HAVE_THREAD`, and `-static`. It strips `zstd`, checks that it is
static and that it round-trips 1 MB in each of the five formats. It
writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of `zstd` and `zstdmt`, a round trip
of 3 MB in each format with `-T0`, `unzstd`, `zstd -V` in a `scratch`
container, and `scripts/pkg.py linked`.

## Licence

Zstandard is BSD-3-Clause OR GPL-2.0-only. zlib is Zlib, liblzma is
0BSD, the library of lz4 is BSD-2-Clause. The binary also links musl
(MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
