# sshpass

sshpass 1.10, the non-interactive password authentication of `ssh`,
fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `sshpass`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.10`, or
`1.10.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `sshpass-RELEASE-linux-ARCH.tar.gz` | `./bin/sshpass` |
| `sshpass-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `sshpass-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `sshpass-1.10.tar.gz`, the release
tarball of upstream.

## Features

On: each option of sshpass 1.10. The password comes from the command
line (`-p`), a file (`-f`), a file descriptor (`-d`) or the variable
`SSHPASS` (`-e`). `-P` sets the text of the prompt. `-V` reports the
version.

Off: the manual page is not in the archive.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`. It
follows the recipe of soarpkgs 55c774a
(`binaries/sshpass/static.musl.source.yaml`): configure and make.

1. It downloads the release tarball of SourceForge and checks its
   SHA-256. Upstream signs no file. It fetches the tag `v1.10` of the
   git repository of upstream, checks that the tag is the commit of
   `pkg.toml`, and checks that each file of the commit is in the tarball
   with the same bytes.
2. It runs `configure` (`--enable-year2038`) and `make` with `-static`.
   GNU ld writes the map of the link.
3. It strips the binary, checks that it is static, its version, and a
   password prompt. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `sshpass -V`, the password of `-p`, `-f`
and `-e` to a program that asks for it on its terminal, the exit 5 for a
wrong password, `sshpass -V` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

sshpass is GPL-2.0-or-later (`COPYING` and `main.c` of the source). The
release tarball is the source asset. The binary also links musl (MIT)
and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its
static link with no condition on the source (`[[exception]]` of
`pkg.toml`).

The recipe is of this repository (0BSD).
