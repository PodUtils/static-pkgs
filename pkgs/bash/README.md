# bash

GNU bash 5.3 with the official patches 1 to 20 (`5.3.20`), fully static
with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64). It uses its built-in
readline and links ncurses 6.6 (with the entries of the common terminals
built in), built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`5.3.20`, or
`5.3.20.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `bash-RELEASE-linux-ARCH.tar.gz` | `./bin/bash` |
| `bash-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `bash-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `bash-5.3.tar.gz` and its signature
`.sig`, each official patch `bash53-001` to `bash53-020` and its
signature `.sig`, and `ncurses-6.6.tar.gz` and its signature `.sig`.

## Features

On: the line editor (readline) and the history, job control, arrays and
associative arrays, process substitution, `/dev/tcp` and `/dev/udp`, the
programmable completion. The terminal entries of xterm, screen, tmux,
linux, vt100 and others are in the binary: a host with no terminfo
database works. Off: the loadable builtins (`enable -f` needs `dlopen`),
the translations (NLS), the malloc of bash (bash uses the malloc of musl).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `7C0135FB088AAF6C66C650B9BB5869F064EA74AB` (Chet Ramey;
the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag `bash-5.3` of
`git.savannah.gnu.org` at the commit of `pkg.toml`, and that each file of
the commit has the same bytes in the tarball, but `po/ka.gmo` (the release writes it again). It builds ncurses, checks
the SHA-256 and the signature of each patch (a `[[dep]]` of `pkg.toml`),
applies the patches in order, and checks `PATCHLEVEL` of
`patchlevel.h`. It runs `configure --enable-static-link
--without-bash-malloc --with-curses` and `make`, strips `bash`, checks
that it is static, the version, arrays and associative arrays. It writes
`linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, a script with arrays,
arithmetic, a pipe, process substitution and a job, `bash --version` in a
`scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU bash (with its readline) is GPL-3.0-or-later; ncurses is an MIT-style
licence. The tarballs and the patches are source assets. The binary also
links musl (MIT) and the runtime of GCC: the GCC Runtime Library
Exception 3.1 allows its static link with no condition on the source
(`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
