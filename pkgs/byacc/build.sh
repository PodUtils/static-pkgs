#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static Berkeley yacc in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of byacc and of each [[dep]]. /out/dist:
#   byacc-RELEASE-linux-ARCH.tar.gz  ./bin/yacc, ./bin/byacc
#   byacc-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   byacc-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source

# byacc: the backtracking extension of btyacc (%destructor, %locations,
# backtracking with [ ]). GNU ld writes the map of the link to
# /work/maps/yacc.map.
cd "$tree"
./configure --prefix=/usr --enable-btyacc LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/yacc" /work/stage/bin/yacc
ln -s yacc /work/stage/bin/byacc
stage_check
b=/work/stage/bin
line=$($b/yacc -V | head -n1)
case $line in *" $PKG_VERSION") ;; *) die "yacc -V gives '$line'" ;; esac
pack byacc /work/stage
linked
finish
