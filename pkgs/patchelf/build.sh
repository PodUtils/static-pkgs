#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static patchelf in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of patchelf and of each [[dep]]. /out/dist:
#   patchelf-RELEASE-linux-ARCH.tar.gz  ./bin/patchelf
#   patchelf-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   patchelf-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start g++
pkg_source

# patchelf: C++, static with libstdc++ of GCC. GNU ld writes the map of
# the link to /work/maps/patchelf.map.
cd "$tree"
./configure --prefix=/usr LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/patchelf" /work/stage/bin/patchelf
stage_check
b=/work/stage/bin
[ "$($b/patchelf --version)" = "patchelf $PKG_VERSION" ] || die "patchelf --version is not $PKG_VERSION"
printf 'int main(void) { return 0; }\n' > /work/t.c
cc -o /work/t /work/t.c
$b/patchelf --set-rpath /opt/x /work/t
[ "$($b/patchelf --print-rpath /work/t)" = /opt/x ] || die "patchelf does not set the rpath"
/work/t || die "the program fails after patchelf"
pack patchelf /work/stage
linked
finish
