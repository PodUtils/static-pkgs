#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static tree in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of tree and of each [[dep]]. /out/dist:
#   tree-RELEASE-linux-ARCH.tar.gz  ./bin/tree
#   tree-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   tree-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# tree: static, with the colors of LS_COLORS, JSON (-J), XML (-X) and HTML
# (-H) output. GNU ld writes the map of the link to /work/maps/tree.map.
cd "$tree"
make -j"$(nproc)" CC=cc CFLAGS="-O2 -std=c11 -D_DEFAULT_SOURCE -D_FILE_OFFSET_BITS=64" \
    LDFLAGS="-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/tree" /work/stage/bin/tree
stage_check
b=/work/stage/bin
line=$($b/tree --version)
case $line in "tree v$PKG_VERSION "*) ;; *) die "tree --version gives '$line'" ;; esac
mkdir -p /work/t/a/b
touch /work/t/a/b/f
[ "$($b/tree --noreport -i /work/t | tr '\n' ' ')" = "/work/t a b f " ] || die "tree lists the tree in another way"
pack tree /work/stage
linked
finish
