# tree

tree 2.2.1, the lister of directories as a tree, fully static with
musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.2.1`, or
`2.2.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `tree-RELEASE-linux-ARCH.tar.gz` | `./bin/tree` |
| `tree-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `tree-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each option of tree, the colors of `LS_COLORS`, the output as JSON
(`-J`), XML (`-X`) and HTML (`-H`), `.gitignore` files (`--gitignore`).
Off: nothing of note.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream signs no tarball), the tag `2.2.1` of gitlab.com/OldManProgrammer/unix-tree at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `make` with `-static`, strips `tree`, checks that it is static, the version, and a listing. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version`, a listing as text and as JSON, `tree --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

tree is GPL-2.0-or-later; its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
