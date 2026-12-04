# vim

Vim 9.2 with the patches 1-1456, fully static with musl, for a Linux
host (each of `hosts` in `pkg.toml`): `vim`, `xxd`, and the links `vi`, `view`, `ex`,
`rvim`, `rview` and `vimdiff`. It links ncurses 6.6 (the entries of the
common terminals are built in) and libacl 2.4.0 with libattr 2.6.0, each
built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`9.2.1456`, or
`9.2.1456.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `vim-RELEASE-linux-ARCH.tar.gz` | `./bin/vim`, `./bin/xxd`, `./bin/vi`, `./bin/view`, `./bin/ex`, `./bin/rvim`, `./bin/rview`, `./bin/vimdiff` |
| `vim-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `vim-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses, attr, acl).

## Features

On: the huge features: the terminal window (`:terminal`, libvterm),
channels and jobs, the netbeans interface, spell, diff, folding, syntax,
`+clipboard_provider` and OSC 52, multibyte and UTF-8, ACLs (Vim keeps
the ACL of a file that it writes), the persistent undo, the crypt
methods blowfish2 and zip.
Off: the GUI and X11 (and the X11 clipboard), the interpreters (Perl,
Python, Ruby, Lua, TCL, MzScheme: each needs a shared library),
libsodium (the crypt method xchacha20), canberra (sounds), GPM, SELinux,
NLS. The archive has no runtime files (syntax, plugins, help,
`defaults.vim`): Vim runs with no runtime files; set `VIMRUNTIME` to the
`runtime/` directory of the source asset or of the host for them.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `v9.2.1456` of github.com/vim/vim and checks that it is the commit of `pkg.toml`. The source asset is the git archive of that commit; upstream signs no tarball. It builds ncurses, libattr and libacl, runs `configure --with-features=huge` and `make` with `-static`, strips each program, checks that it is static, the patch number, and a sort in Ex mode. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `vim --version` (the patch number, the huge version without GUI, the features), a sort in Ex mode, `xxd -p` and `xxd -r`, `vim --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

Vim and xxd are under the Vim licence (GPL-compatible charityware); ncurses is an MIT-style licence; libacl and libattr are LGPL-2.1-or-later. Their sources are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
