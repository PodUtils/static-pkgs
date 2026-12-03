#!/bin/sh
# shellcheck disable=SC2154 # pkglib2.sh sets tree.
# Build the static GNU which in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkg_source_tarball of scripts/pkglib2.sh gets the source
# with no tag.
#
# Out: /out/source: the release tarball of GNU and its signature.
# /out/dist:
#   which-RELEASE-linux-ARCH.tar.gz  ./bin/which
#   which-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   which-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start g++
pkg_source

# configure and make, as nixpkgs (pkgsStatic.which) of soarpkgs. The
# configure of which 2.26 also checks for a C++ compiler (g++). getopt.h
# of which 2.26 declares getopt() with no prototype: C23, the default of
# GCC 15, refuses it, so the build uses gnu17. GNU ld writes the map of
# the link to /work/maps/which.map.
cd "$tree"
./configure --prefix=/usr CFLAGS="$CFLAGS -std=gnu17" LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
install -m 0755 "$tree/which" /work/stage/bin/which
stage_check
line=$(/work/stage/bin/which --version | head -n1)
case $line in "GNU which v$PKG_VERSION,"*) ;; *) die "which --version gives '$line'" ;; esac
[ "$(PATH=/usr/bin:/bin /work/stage/bin/which sh)" = /bin/sh ] || die "which sh fails"
pack which /work/stage
linked
finish
