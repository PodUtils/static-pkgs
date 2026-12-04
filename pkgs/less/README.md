# less

less 710, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`less` and `lessecho` (less 710 has no program `lesskey`:
`less` reads a lesskey source file itself). It links ncurses 6.6 (with the entries
of the common terminals built in) and PCRE2 10.49, each built from its
pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`710`, or
`710.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `less-RELEASE-linux-ARCH.tar.gz` | `./bin/less`, `./bin/lessecho` |
| `less-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `less-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses, pcre2).

## Features

On: the patterns of PCRE2, the terminal of ncurses (xterm, screen, tmux,
linux, vt100 and others are built in: a host with no terminfo database
works), lesskey source files (`~/.config/lesskey`), the command `v` (the editor `vi`, or `VISUAL`
and `EDITOR`). Off: nothing of note.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `AE27252BD6846E7D6EAE1DD6F153A7C833235259` (Mark Nudelman, the author; the key comes from keys.openpgp.org), the tag `v710` of github.com/gwsw/less at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds ncurses and PCRE2, runs `configure --with-regex=pcre2` with `-static` and `make`, strips each program, checks that it is static, the version, and `less -F` on a file. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `less --version`, `less` to a pipe, `less` with `TERM=xterm-256color` and no terminfo database, `lessecho`, `less --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

less is GPL-3.0-or-later OR the Less License (BSD-2-Clause style); ncurses is an MIT-style licence; PCRE2 is BSD-3-Clause WITH PCRE2-exception. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
