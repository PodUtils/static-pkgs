# dos2unix

dos2unix 7.5.7, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`dos2unix`, `unix2dos` and the links `mac2unix` and `unix2mac`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`7.5.7`, or
`7.5.7.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `dos2unix-RELEASE-linux-ARCH.tar.gz` | `./bin/dos2unix`, `./bin/unix2dos`, `./bin/mac2unix`, `./bin/unix2mac` |
| `dos2unix-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `dos2unix-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: Unicode (UTF-16 little and big endian input, UTF-8 and GB18030
output, the byte order mark options), large files, the conversion of
files in place or to a new file, the info mode (`-i`).
Off: NLS (no message catalogs: the messages are in English).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `F8F1BEA490496A09CCA328CC38C1F572B12725BE` (Erwin Waterlander, the author; the key comes from keys.openpgp.org), the tag `dos2unix-7.5.7` of git.code.sf.net/p/dos2unix/dos2unix at the commit of `pkg.toml`, and that each file of the directory `dos2unix/` of the commit has the same bytes in the tarball (but `po/dos2unix.pot`: the release writes it again with a new date). It runs `make` with `-static`, strips each program, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, `unix2dos` and `dos2unix` on a file, UTF-16 to UTF-8, `dos2unix --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

dos2unix is BSD-2-Clause. Its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
