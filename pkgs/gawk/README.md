# gawk

GNU awk 5.4.2, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`gawk` and the link `awk`. It links GMP 6.3.0, MPFR 4.2.2, GNU readline
8.3 and ncurses 6.6, each built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`5.4.2`, or
`5.4.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `gawk-RELEASE-linux-ARCH.tar.gz` | `./bin/gawk`, `./bin/awk` |
| `gawk-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `gawk-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (gmp, mpfr, ncurses, readline).

## Features

On: each feature of gawk 5.4 (the debugger, the persistent
memory, namespaces, `--pretty-print`, `--profile`), big
numbers with `-M` (GMP, MPFR) when the release has them, line editing
and history in the debugger (`gawk -D`, GNU readline). Off: dynamic
extensions (`@load` needs `dlopen`), the translations (NLS).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `D1967C63788713177D861ED7DF597815937EC0D2` (Arnold Robbins; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag `gawk-5.4.2` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds each `[[dep]]` from its checked tarball, runs `configure --disable-extensions --with-readline --with-mpfr` with `-static`, and `make`. It strips `gawk`, checks that it is static, the version and a program. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of both names, arrays, `gsub`, `printf`, `-M` when the build has MPFR, `gawk --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU awk is GPL-3.0-or-later; GMP is LGPL-3.0-or-later OR GPL-2.0-or-later; MPFR is LGPL-3.0-or-later; GNU readline is GPL-3.0-or-later; ncurses is an MIT-style licence. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
