#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static zstd in the pinned Alpine container (scripts/build.sh
# starts it). scripts/pkgscripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of zstd and its signature, and the source
# of each [[dep]] (zlib, xz, lz4). /out/dist:
#   zstd-RELEASE-linux-ARCH.tar.gz      ./bin/zstd and the links zstdmt,
#                                       unzstd, zstdcat to zstd
#   zstd-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   zstd-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
dep_zlib
dep_xz
dep_lz4

# zstd: the program with threads and the formats of zlib, liblzma and
# lz4. CPPFLAGS and LDFLAGS go in the environment: the Makefile adds the
# flags of each format to them. GNU ld writes the map of the link to
# /work/maps/zstd.map.
LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" make -C "$tree/programs" -j"$(nproc)" zstd-release \
    HAVE_ZLIB=1 HAVE_LZMA=1 HAVE_LZ4=1 HAVE_THREAD=1
cp "$tree/programs/zstd" /work/stage/bin/zstd
for l in zstdmt unzstd zstdcat; do
    ln -s zstd "/work/stage/bin/$l"
done
stage_check
b=/work/stage/bin
$b/zstd -vV
line=$($b/zstd -V)
case $line in *" v$PKG_VERSION,"*) ;; *) die "zstd -V gives '$line'" ;; esac
for f in zlib lzma lz4; do
    $b/zstd -vvV 2>&1 | grep -qi "$f" || die "zstd has no support of $f"
done
head -c 1000000 /dev/urandom > /work/f
for fmt in zstd gzip xz lzma lz4; do
    $b/zstd -q -c --format="$fmt" /work/f | $b/zstdcat | cmp -s - /work/f || die "zstd does not round-trip $fmt"
done
pack zstd /work/stage
linked dep:zlib dep:xz dep:lz4
finish
