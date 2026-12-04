# which

GNU which 2.26, the tool that shows the full path of a command, fully
static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `which`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.26`, or
`2.26.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `which-RELEASE-linux-ARCH.tar.gz` | `./bin/which` |
| `which-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `which-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `which-2.26.tar.gz`, the release
tarball of GNU, and its signature `which-2.26.tar.gz.sig`.

## Features

On: each option of GNU which 2.26: `-a` (each match in `PATH`),
`--read-alias` and `--read-functions` (the aliases and functions of the
shell on standard input), `--skip-dot`, `--skip-tilde`, `--show-dot`,
`--show-tilde`, `--tty-only`, and `--version`.

Off: the manual page and the info manual are not in the archive.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`. It
follows the recipe of soarpkgs 55c774a
(`binaries/which/static.nixpkgs.stable.yaml`, the static which of
nixpkgs): configure and make.

1. It downloads the release tarball of ftp.gnu.org and checks its
   SHA-256 and its signature by the key of Carlo Wood, the maintainer
   (`keys/`, from `gnu-keyring.gpg` of ftp.gnu.org). Upstream has no
   tag: `pkg_source_tarball` of `scripts/pkglib2.sh` gets this source
   with no tag (the owner, 2026-12-03).
2. It runs `configure` and `make` with `-static` and `-std=gnu17`
   (`getopt.h` of which 2.26 has a declaration that C23 refuses). GNU ld
   writes the map of the link.
3. It strips the binary, checks that it is static, its version, and
   `which sh`. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `which --version`, a command in `PATH`
(also with `-a` and `--read-alias`), the exit 1 for a missing command,
`which --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU which is GPL-3.0-or-later (`COPYING` and `which.c` of the source);
`bash.c` of the source is GPL-2.0-or-later. The release tarball and its
signature are source assets. The binary also links musl (MIT) and the
runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static
link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
