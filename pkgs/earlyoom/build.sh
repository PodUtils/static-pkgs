#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static earlyoom in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of earlyoom and of each [[dep]]. /out/dist:
#   earlyoom-RELEASE-linux-ARCH.tar.gz  ./bin/earlyoom
#   earlyoom-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   earlyoom-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# earlyoom: static. The Makefile compiles and links in one step:
# -save-temps=obj keeps the objects for the map of GNU ld
# (/work/maps/earlyoom.map). The version comes from the tag (the git
# archive has no .git).
cd "$tree"
make -j"$(nproc)" earlyoom VERSION="v$PKG_VERSION" LDFLAGS="-static -save-temps=obj -Wl,-Map=/work/maps/"
cd /
cp "$tree/earlyoom" /work/stage/bin/earlyoom
stage_check
b=/work/stage/bin
$b/earlyoom -h 2>&1 | head -n 2
$b/earlyoom -h 2>&1 | grep -q "earlyoom v$PKG_VERSION" || die "earlyoom -h has not the version $PKG_VERSION"
pack earlyoom /work/stage
linked
finish
