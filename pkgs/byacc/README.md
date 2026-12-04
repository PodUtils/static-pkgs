# byacc

Berkeley yacc (byacc) 20260126, fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `yacc` and the link `byacc`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`20260126`, or
`20260126.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `byacc-RELEASE-linux-ARCH.tar.gz` | `./bin/yacc`, `./bin/byacc` |
| `byacc-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `byacc-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: the backtracking extension of btyacc (`--enable-btyacc`: `%destructor`,
`%locations`, backtracking with `[ ]`), the options of bison
(`-H`, `--defines`, `-o`) that byacc knows.
Off: nothing of note.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `19882D92DDA4C400C22C0D56CC2AF4472167BE03` (Thomas E. Dickey, the maintainer; the key of pkgs/tmux), the tag `t20260126` of github.com/ThomasDickey/byacc-snapshots (the snapshots of the maintainer) at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `configure --enable-btyacc` and `make` with `-static`, strips the program, checks that it is static and the version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `yacc -V`, a parser and its header from a grammar, `yacc -V` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

Berkeley yacc is in the public domain. Its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
