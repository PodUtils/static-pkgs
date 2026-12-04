# diffutils

GNU diffutils 3.12, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `diff`, `cmp`, `diff3` and `sdiff`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.12`, or
`3.12.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `diffutils-RELEASE-linux-ARCH.tar.gz` | `./bin/diff`, `./bin/cmp`, `./bin/diff3`, `./bin/sdiff` |
| `diffutils-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `diffutils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: all options of GNU diffutils. `diff3` and `sdiff` run the `diff` of
`PATH` (`--diff-program` gives another). Off: the translations (NLS).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `155D3FC500C834486D1EEA677FD9FCCB000BEEEE` (Jim Meyering; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag `v3.12` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `configure` with `-static` and `make`, strips each program, checks that it is static, the version of each, and a unified diff. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, `diff -u`, `cmp`, a merge of `diff3`, `diff --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU diffutils is GPL-3.0-or-later; its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
