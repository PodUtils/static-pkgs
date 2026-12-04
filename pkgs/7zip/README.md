# 7zip

7zz of 7-Zip 26.06, the console program of 7-Zip with each format and
codec, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64). The
static `7zzs` of upstream links glibc; this recipe builds 7zz from the
official source tarball with musl.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`26.06`, or
`26.06.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `7zip-RELEASE-linux-ARCH.tar.gz` | `./bin/7zz` |
| `7zip-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `7zip-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `7z2606-src.tar.xz` of upstream.

## Features

On: each format and codec of `Bundles/Alone2` (7z, zip, tar, xz, gzip,
bzip2, zstd, RAR and RAR5 to unpack, iso, wim, cab, and the others of
`7zz i`), AES-256 with a password, the threads of the codecs. Off: the
assembler code of the codecs (`USE_ASM`: x86 needs the assembler asmc or
uasm, which Alpine does not have). The C code of each codec is in use; it
is slower, not different in its output.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. 7-Zip signs no tarball: the
build checks the SHA-256 of `7z2606-src.tar.xz` (the digest of the asset
of the GitHub release of ip7z/7zip, the repository of Igor Pavlov), the
light tag `26.06` at the commit of `pkg.toml`, and that each file of the
commit is in the tarball with the same text. The tarball has no top
directory and CRLF line ends, so `pkg_source` of `pkglib.sh` does not
fit: the build compares with `diff --strip-trailing-cr`. It runs `make -f
makefile.gcc` in `CPP/7zip/Bundles/Alone2` with `-static`. It strips the
program, checks that it is static, its version, the formats of `7zz i`,
and a round trip in 7z, zip and tar. It writes `linked.txt` from the map
of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, the version (`7zz i`: its first line is
empty, so the check reads the line `7-Zip`), a round trip and a test in
7z, zip, tar, xz and bzip2, an archive with AES and a password (a wrong
password fails), the version in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

7-Zip is LGPL-2.1-or-later; the RAR codecs are LGPL-2.1-or-later with the
unRAR licence restriction (they must not be used to make a RAR
compressor); `LzfseDecoder.cpp` and `C/ZstdDec.c` are BSD-3-Clause;
`C/Xxh64.c` is BSD-2-Clause (`DOC/License.txt` of the source). The
tarball is a source asset. The binary also links musl (MIT) and the
runtime of GCC with libstdc++: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
