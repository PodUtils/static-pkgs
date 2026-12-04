# xz

XZ Utils 5.8.4, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`xz`, `xzdec`, `lzmadec`, `lzmainfo`, and the names `unxz`, `xzcat`,
`lzma`, `unlzma` and `lzcat` (symbolic links to `xz`).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`5.8.4`, or
`5.8.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `xz-RELEASE-linux-ARCH.tar.gz` | `./bin/xz`, `xzdec`, `lzmadec`, `lzmainfo`, and the links `unxz`, `xzcat`, `lzma`, `unlzma`, `lzcat` |
| `xz-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `xz-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `xz-5.8.4.tar.xz` and its signature
`xz-5.8.4.tar.xz.sig`.

## Features

On: threads (`-T`), all filters and formats of liblzma (xz, lzma, raw,
lzip decoder), the CRC and SHA-256 checks. Off: the scripts `xzgrep`,
`xzdiff`, `xzless` and `xzmore` (GPL-2.0-or-later shell scripts, not
programs), the translations (NLS).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `3690C240CE51B4670D30AD1C38EE757D69184620` (Lasse
Collin), the tag `v5.8.4` at the commit of `pkg.toml`, and that each file
of the commit has the same bytes in the tarball. It runs `configure` and
`make` with `-all-static`, strips the programs, checks that each is
static, and that `xz`, `xzcat`, `xzdec`, `lzma` and `lzcat` round-trip
1 MB. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each name, a round trip of
3 MB with `xz -T0`, `unxz`, `xzdec`, `lzma` and `lzmadec`, `xz -l`,
`xz --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

The programs and liblzma of XZ Utils are 0BSD. The binaries also link
musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
