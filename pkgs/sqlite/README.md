# sqlite

SQLite 3.54.1, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
the shell `sqlite3`, `sqldiff` and `sqlite3_rsync`. They link libedit
(line editing and history), ncurses 6.6 and zlib 1.4, each built from
its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.54.1`, or
`3.54.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `sqlite-RELEASE-linux-ARCH.tar.gz` | `./bin/sqlite3`, `./bin/sqldiff`, `./bin/sqlite3_rsync` |
| `sqlite-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `sqlite-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, ncurses, libedit).

## Features

On: each extension of `--enable-all` (FTS3, FTS4, FTS5, RTREE, GEOPOLY,
SESSION, DBPAGE, DBSTAT, CARRAY, column metadata), JSON, the math
functions, the UPDATE/DELETE LIMIT clause, `--version` of `sqldiff` and
`sqlite3_rsync` (a patch of this recipe:
`patches/sqlite-3.54.1-version.patch`; the source id of the programs
ends in `alt1`, the mark of SQLite for a changed source tree), threads, line editing and
history (libedit), the `.archive` command and the `zipfile` table
(zlib).
Off: loadable extensions (a static program cannot load a shared object),
the TCL interface and `sqlite3_analyzer` (they need a TCL library), ICU,
readline (GNU readline is GPL-3.0; libedit is BSD).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `version-3.54.1` of github.com/sqlite/sqlite (the mirror of upstream) and checks that it is the commit of `pkg.toml`. The source asset is the git archive of that commit (the canonical source tree, as `sqlite-src` of upstream); upstream signs no tarball. It applies the patch, builds zlib, ncurses and libedit, runs `configure` and `make` with `-static`, strips each program, checks that it is static, and runs a JSON query. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, JSON, FTS5, RTREE, the math functions, `sqldiff` of two databases, `.archive` (zlib), `sqlite3 --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

SQLite is in the public domain; libedit is BSD-3-Clause; ncurses is an MIT-style licence; zlib is Zlib. Their sources and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
