# rlwrap

rlwrap 0.48, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`rlwrap`, the line editor for any command that reads lines. It links
GNU readline 8.3 and ncurses 6.6 (the entries of the common terminals
are built in), each built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.48`, or
`0.48.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `rlwrap-RELEASE-linux-ARCH.tar.gz` | `./bin/rlwrap` |
| `rlwrap-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `rlwrap-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses, readline).

## Features

On: GNU readline (history, completion files, `-f`, `-H`, the readline
commands of `~/.inputrc`), multibyte input, the private readline
variable for a tidy screen after a resize.
Off: filters in Perl or Python (`-z`): they are scripts of the host; the
option works when the host has the interpreter and the filter files of
the source asset (`filters/`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream signs no tarball), the tag `v0.48` of github.com/hanslub42/rlwrap at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds ncurses and readline, runs `configure` and `make` with `-static`, strips the program, checks that it is static and the version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `rlwrap --version`, `rlwrap cat` with a pipe, `rlwrap --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

rlwrap is GPL-2.0-or-later; GNU readline is GPL-3.0-or-later (the static program is GPL-3.0-or-later as a whole); ncurses is an MIT-style licence. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
