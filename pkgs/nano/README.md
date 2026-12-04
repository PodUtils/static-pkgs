# nano

GNU nano 9.3, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`nano` and the link `rnano` (the restricted mode). It links ncurses 6.6
(wide characters; the entries of the common terminals are built in),
built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`9.3`, or
`9.3.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `nano-RELEASE-linux-ARCH.tar.gz` | `./bin/nano`, `./bin/rnano` |
| `nano-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `nano-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses).

## Features

On: UTF-8, colors and syntax highlighting (with the syntax files of the
host or of `--rcfile`), the file browser, justify, the linter, the
formatter, the speller, the mouse, search and position histories,
multiple buffers, line numbers, word completion, `nanorc` files
(`/etc/nanorc`, `~/.config/nano/nanorc`). A host with no terminfo
database works for the common terminals.
Off: libmagic (it needs the database of `file`), NLS (no message
catalogs). The archive has no syntax files: use the files of
`/usr/share/nano` of the host or of the source asset (`syntax/`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `168E6F4297BFD7A79AFD4496514BBE2EB8E1961F` (Benno Schulenberg, the maintainer; the key is in https://ftp.gnu.org/gnu/gnu-keyring.gpg), the tag `v9.3` of git.savannah.gnu.org/git/nano.git at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds ncurses, runs `configure` and `make` with `-static`, strips the program, checks that it is static, and checks the version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `nano --version` and its feature list, `nano --help`, `nano --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU nano is GPL-3.0-or-later; ncurses is an MIT-style licence. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
