#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static SQLite in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of sqlite and of each [[dep]]. /out/dist:
#   sqlite-RELEASE-linux-ARCH.tar.gz  ./bin/sqlite3, ./bin/sqldiff, ./bin/sqlite3_rsync
#   sqlite-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   sqlite-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start tcl
pkg_source
apply_patches
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_ncurses
dep_ac libedit CFLAGS="-O2 -fPIC"

# SQLite: the canonical source tree (tclsh of Alpine makes the
# amalgamation), each extension of --enable-all, the UPDATE/DELETE LIMIT
# clause, no loadable extensions (a static program cannot load one), no
# TCL interface. The patch adds --version to sqldiff. The shell links
# libedit (line editing and history) and zlib (the .archive command and
# the zipfile table). GNU ld writes the map of each link to
# /work/maps/PROGRAM.map; the programs compile and link in one step, and
# -save-temps=obj keeps their objects for linked.txt.
cd "$tree"
./configure --prefix=/usr --disable-shared --disable-tcl --disable-load-extension --enable-all \
    --enable-update-limit --disable-readline --editline \
    --with-readline-cflags="-I$deps/libedit/include" \
    --with-readline-ldflags="$(pkgconf --static --libs libedit)" \
    CFLAGS="-O2 $CPPFLAGS" LDFLAGS="$LDFLAGS -static -save-temps=obj -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)" sqlite3 sqldiff sqlite3_rsync
cd /
cp "$tree/sqlite3" /work/stage/bin/sqlite3
cp "$tree/sqldiff" /work/stage/bin/sqldiff
cp "$tree/sqlite3_rsync" /work/stage/bin/sqlite3_rsync
stage_check
b=/work/stage/bin
line=$($b/sqlite3 --version | head -n1)
case $line in "$PKG_VERSION "*) ;; *) die "sqlite3 --version gives '$line'" ;; esac
[ "$($b/sqlite3 :memory: "select json_extract(json_object('a', 2), '\$.a') * 21")" = 42 ] || die "sqlite3 json fails"
pack sqlite /work/stage
linked dep:zlib dep:ncurses dep:libedit
finish
