# execline

execline 2.10.0.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): the multicall binary `execline` and a link to it for each
command (`execlineb`, `if`, `foreground`, `backtick`, `redirfd`,
`pipeline`, `forx`, `importas`, `define`, `eltest`, and the others). It
links skalibs 2.16.0.0, built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.10.0.0`, or
`2.10.0.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `execline-RELEASE-linux-ARCH.tar.gz` | `./bin/execline`, `./bin/background`, `./bin/backtick`, `./bin/case`, `./bin/cd`, `./bin/define`, `./bin/dollarat`, `./bin/dollarsharp`, `./bin/elgetopt`, `./bin/elgetpositionals`, `./bin/elglob`, `./bin/eltest`, `./bin/emptyenv`, `./bin/envfile`, `./bin/exec`, `./bin/execlineb`, `./bin/exit`, `./bin/export`, `./bin/export-array`, `./bin/fdblock`, `./bin/fdclose`, `./bin/fdmove`, `./bin/fdreserve`, `./bin/fdswap`, `./bin/forbacktickx`, `./bin/foreground`, `./bin/forstdin`, `./bin/forx`, `./bin/getcwd`, `./bin/getpid`, `./bin/heredoc`, `./bin/homeof`, `./bin/if`, `./bin/ifelse`, `./bin/ifte`, `./bin/ifthenelse`, `./bin/importas`, `./bin/loopwhilex`, `./bin/multidefine`, `./bin/multisubstitute`, `./bin/pipeline`, `./bin/piperw`, `./bin/redirfd`, `./bin/runblock`, `./bin/shift`, `./bin/trap`, `./bin/tryexec`, `./bin/umask`, `./bin/unexport`, `./bin/wait`, `./bin/withstdinas` |
| `execline-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `execline-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (skalibs).

## Features

On: each command of execline, as links to one multicall binary (the
command is the name of the link, or the first argument of `execline`),
`execline --version` (a patch of this recipe:
`patches/execline-2.10.0.0-version.patch`).
Off: the shared library libexecline (the static library is in the
binary). The commands are not in `/usr/bin` of the archive: put `./bin`
in `PATH`, as execlineb scripts call the commands by name.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream signs no tarball), the tag `v2.10.0.0` of github.com/skarnet/execline (the mirror of git.skarnet.org) at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It applies the patch, builds skalibs, runs `configure --enable-multicall --enable-static-libc` and `make`, strips the program, checks that it is static, the version and `execlineb`. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `execline --version`, scripts of `execlineb` with `define`, `backtick`, `ifelse`, `eltest`, `forx` and `pipeline`, `execline define`, `execline --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

execline and skalibs are ISC. Their tarballs and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
