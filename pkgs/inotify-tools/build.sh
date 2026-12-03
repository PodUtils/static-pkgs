#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static inotify-tools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of inotify-tools and of each [[dep]]. /out/dist:
#   inotify-tools-RELEASE-linux-ARCH.tar.gz  ./bin/inotifywait, ./bin/inotifywatch, ./bin/fsnotifywait, ./bin/fsnotifywatch
#   inotify-tools-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   inotify-tools-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start autoconf automake libtool g++
pkg_source
apply_patches

# inotify-tools: autogen.sh makes configure (the git archive has none);
# the static libinotifytools in each program, fanotify (fsnotifywait and
# fsnotifywatch are the same programs under the fanotify names), no
# doxygen. The patch gives configure.ac the version of the tag. libtool
# links with -all-static; GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./autogen.sh
./configure --prefix=/usr --disable-shared --enable-static --enable-all-static --disable-doxygen || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/src/inotifywait" /work/stage/bin/inotifywait
cp "$tree/src/inotifywatch" /work/stage/bin/inotifywatch
ln -s inotifywait /work/stage/bin/fsnotifywait
ln -s inotifywatch /work/stage/bin/fsnotifywatch
stage_check
b=/work/stage/bin
line=$($b/inotifywait --help | head -n1)
[ "$line" = "inotifywait $PKG_VERSION" ] || die "inotifywait --help gives '$line'"
pack inotify-tools /work/stage
linked
finish
