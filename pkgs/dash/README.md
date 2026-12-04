# dash

dash 0.5.13.6 (the Debian Almquist shell), fully static with musl, for a
Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `dash`. It links libedit (line editing and
history) and ncurses 6.6, each built from its pinned tarball of
upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.5.13.6`, or
`0.5.13.6.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `dash-RELEASE-linux-ARCH.tar.gz` | `./bin/dash` |
| `dash-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `dash-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses, libedit).

## Features

On: line editing and history of the interactive shell (libedit: `set -o
vi`, `set -o emacs`), `--version` (a patch of this recipe:
`patches/dash-0.5.13.6-version.patch`).
Off: nothing of note. dash has no `sh` link: make one when the host
needs it.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `v0.5.13.6` of git.kernel.org/pub/scm/utils/dash/dash.git and checks that it is the commit of `pkg.toml`. The source asset is the git archive of that commit (the tarball of upstream has no signature, and its host has no HTTPS). It applies the patch, runs `autogen.sh`, builds ncurses and libedit, runs `configure --with-libedit` and `make` with `-static`, strips the program, checks that it is static, the version, and an arithmetic expansion. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `dash --version`, arithmetic, functions, pipes, here-documents, traps, `set -o vi`, `dash --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

dash is BSD-3-Clause (one file of the build is GPL-2.0-or-later); libedit is BSD-3-Clause; ncurses is an MIT-style licence. Their tarballs and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
