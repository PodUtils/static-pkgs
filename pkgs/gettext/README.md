# gettext

The programs of GNU gettext 1.0, fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `msgattrib`, `msgcat`, `msgcmp`, `msgcomm`, `msgconv`,
`msgen`, `msgexec`, `msgfilter`, `msgfmt`, `msggrep`, `msginit`,
`msgmerge`, `msgpre`, `msgunfmt`, `msguniq`, `recode-sr-latin`,
`xgettext` (gettext-tools) and `gettext`, `ngettext`, `printf_gettext`,
`printf_ngettext`, `envsubst` (gettext-runtime).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.0`, or
`1.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `gettext-RELEASE-linux-ARCH.tar.gz` | `./bin/gettext`, `./bin/ngettext`, `./bin/printf_gettext`, `./bin/printf_ngettext`, `./bin/envsubst`, `./bin/msgattrib`, `./bin/msgcat`, `./bin/msgcmp`, `./bin/msgcomm`, `./bin/msgconv`, `./bin/msgen`, `./bin/msgexec`, `./bin/msgfilter`, `./bin/msgfmt`, `./bin/msggrep`, `./bin/msginit`, `./bin/msgmerge`, `./bin/msgpre`, `./bin/msgunfmt`, `./bin/msguniq`, `./bin/recode-sr-latin`, `./bin/xgettext` |
| `gettext-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `gettext-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each program in C, the included libxml2 (ITS rules of `xgettext` for
XML, Glade, AppData and others), the included libunistring, libtextstyle
(colors of `msgcat --color`), threads, each language of `xgettext` (C,
C++, Python, Java, JavaScript, Rust, Go, Shell, Perl, PHP, Lisp, Tcl,
Vala and others).
Off: NLS (the messages are in English), ACLs (the copies of `msginit`
keep no ACL), curses (libtextstyle writes the escape sequences itself),
Java and C# (the formats `.class` and `.dll` of `msgfmt` need their
compilers), the Emacs mode, `spit` in C (it needs json-c and libcurl;
`msgpre` calls `spit`). The shell scripts `gettextize`, `autopoint` and
`gettext.sh` are not in the archive (they need the data files of
gettext).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `E0FFBD975397F77A32AB76ECB6301D9E1BBEAC08` (Bruno Haible, the maintainer; the key of pkgs/curl), the tag `v1.0` of git.savannah.gnu.org/git/gettext.git at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `configure` and `make` with `-all-static`, strips each program, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, a catalog from C source to `.mo` file (`xgettext`, `msginit`, `msgmerge`, `msgfmt`, `msgunfmt`), `msgcat`, `msggrep`, `msgattrib`, `msgconv`, `envsubst`, `gettext`, `msgfmt --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

The tools of GNU gettext are GPL-3.0-or-later; the libraries in them are LGPL-2.1-or-later, MIT (libxml2) and LGPL-3.0-or-later OR GPL-2.0-or-later (libunistring). The tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
