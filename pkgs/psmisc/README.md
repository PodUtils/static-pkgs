# psmisc

psmisc 23.7, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`killall`, `fuser`, `pstree`, `prtstat`, `peekfd` and `pslog`. `pstree`
links the terminfo library of ncurses 6.6 (with the entries of the
common terminals built in), built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`23.7`, or
`23.7.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `psmisc-RELEASE-linux-ARCH.tar.gz` | `./bin/killall`, `./bin/fuser`, `./bin/pstree`, `./bin/prtstat`, `./bin/peekfd`, `./bin/pslog` |
| `psmisc-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `psmisc-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses).

## Features

On: `statx`, the line-drawing characters of the terminal in `pstree`
(ncurses), `peekfd` (amd64 and arm64; on another host only when configure of
psmisc builds it: not on s390x and riscv64).
Off: SELinux and AppArmor (each needs a shared library; a static program
cannot load one), NLS (no message catalogs). No `pstree.x11`: it is a
link to `pstree` for X11 terminals.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by the key `5D2FB320B825D93904D205193938F96BDF50FEA5` (Craig Small, the maintainer; the signing subkey is `5D3DF0F538B327C0AA7A77A2022166C0FF3C84E3`; the key comes from keys.openpgp.org), the tag `v23.7` of gitlab.com/psmisc/psmisc at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds ncurses, runs `configure` and `make` with `-static`, strips each program, checks that it is static, and runs `pstree`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `-V` of each program, `pstree`, `prtstat`, `fuser` and `killall` on a child process, `pstree -V` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

psmisc is GPL-2.0-or-later; ncurses is an MIT-style licence. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
