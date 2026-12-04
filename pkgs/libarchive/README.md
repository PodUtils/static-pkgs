# libarchive

The programs of libarchive 3.8.11, fully static with musl, for a Linux
host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `bsdtar`, `bsdcpio`, `bsdcat` and `bsdunzip`. They
link zlib 1.4, bzip2 1.0.8, liblzma of xz 5.8.4, zstd 1.6.0, lz4 1.11.1,
OpenSSL 4.1.1, expat 2.11.0, attr 2.6.0 and acl 2.4.0, each built from
its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.8.11`, or
`3.8.11.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `libarchive-RELEASE-linux-ARCH.tar.gz` | `./bin/bsdtar`, `bsdcpio`, `bsdcat`, `bsdunzip` |
| `libarchive-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `libarchive-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `libarchive-3.8.11.tar.xz` and its
signature `.asc`, and the tarball of each `[[dep]]` of `pkg.toml` with its
signature (lz4 signs no tarball).

## Features

On: the formats tar (all variants), cpio, pax, shar, zip (with
encryption by OpenSSL), 7zip, rar and rar5 (read), xar (read, with expat), iso9660,
cab, lha, ar, warc, mtree; the filters gzip, bzip2, xz, lzma, lzip, zstd,
lz4, compress, uuencode, grzip and lrzip (external programs); POSIX ACLs
(libacl), extended attributes, iconv of musl. Off: lzop (liblzo2),
libxml2 (the writer of xar needs it; expat reads xar), libb2 (libarchive has a built-in
BLAKE2), Mbed TLS and Nettle (OpenSSL has the digests).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `659C84C0E23EA1FA97E0B58CC040B508D63D2B36` (Martin
Matuska), the tag `v3.8.11` at the commit of `pkg.toml`, and that each
file of the commit has the same bytes in the tarball. It builds each
`[[dep]]` from its checked source, runs `configure` with
`--enable-bsdtar=static` (and the other programs) and each library, and
`make` with `-all-static`. It strips each program, checks that it is
static, the version and the libraries of `bsdtar --version`, a round
trip of tar with six compressions and of 7zip. It
writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each program, round trips
of tar (six compressions), zip (`bsdunzip`), 7zip and cpio (`bsdcpio`),
`bsdcat` of zstd, `bsdtar --version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

libarchive is BSD-2-Clause. zlib is Zlib, bzip2 is bzip2-1.0.6, liblzma
is 0BSD, zstd is BSD-3-Clause OR GPL-2.0-only, lz4 is BSD-2-Clause,
OpenSSL is Apache-2.0, expat is MIT, acl and attr are LGPL-2.1-or-later:
their tarballs are source assets. The binaries also link musl (MIT) and
the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its
static link with no condition on the source (`[[exception]]` of
`pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
