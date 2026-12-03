#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static vnStat in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of vnstat and of each [[dep]]. /out/dist:
#   vnstat-RELEASE-linux-ARCH.tar.gz  ./bin/vnstat, ./bin/vnstatd
#   vnstat-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   vnstat-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start tcl
# examples/init.d/centos and ubuntu are links in git and directories in the tarball.
TREE_DIFF_OK='File /work/tree/examples/init\.d/(centos|ubuntu) is a symbolic link while file .* is a directory'
pkg_source
export PKG_CONFIG="pkgconf --static"
# SQLite: the amalgamation of the canonical source (tclsh of Alpine makes
# it) as the static library libsqlite3.a and its headers.
dep_source sqlite
cd "$dir"
./configure --disable-shared --disable-tcl --disable-load-extension CFLAGS="-O2 -fPIC" || ac_fail
make -j"$(nproc)" libsqlite3.a sqlite3.h
mkdir -p "$deps/sqlite/lib" "$deps/sqlite/include"
cp libsqlite3.a "$deps/sqlite/lib/"
cp sqlite3.h src/sqlite3ext.h "$deps/sqlite/include/"
dep_use sqlite
cd /

# vnStat: vnstat and the daemon vnstatd with SQLite, no image output
# (vnstati needs libgd). GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-image-output \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)" vnstat vnstatd
cd /
cp "$tree/vnstat" /work/stage/bin/vnstat
cp "$tree/vnstatd" /work/stage/bin/vnstatd
stage_check
b=/work/stage/bin
line=$($b/vnstat --version | head -n1)
case $line in "vnStat $PKG_VERSION "*) ;; *) die "vnstat --version gives '$line'" ;; esac
pack vnstat /work/stage
linked dep:sqlite
finish
