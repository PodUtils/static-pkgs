#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static squashfs-tools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of squashfs-tools and of each [[dep]]. /out/dist:
#   squashfs-tools-RELEASE-linux-ARCH.tar.gz  ./bin/mksquashfs, ./bin/unsquashfs, ./bin/sqfstar, ./bin/sqfscat
#   squashfs-tools-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   squashfs-tools-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
# version.mk has the export-subst of .gitattributes: the release fills in the version and the date.
TREE_DIFF_OK='squashfs-tools/version.mk'
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_xz
dep_ac lzo CFLAGS="-O2 -fPIC"
dep_lz4
dep_zstd

# squashfs-tools: each compressor (gzip, xz, LZO, LZ4, zstd; gzip is the
# default), extended attributes, no manual pages. GNU ld writes the map
# of each link to /work/maps/PROGRAM.map.
make -C "$tree/squashfs-tools" -j"$(nproc)" GZIP_SUPPORT=1 XZ_SUPPORT=1 LZO_SUPPORT=1 LZ4_SUPPORT=1 \
    ZSTD_SUPPORT=1 COMP_DEFAULT=gzip XATTR_SUPPORT=1 XATTR_OS_SUPPORT=1 EXTRA_CFLAGS="$CPPFLAGS" \
    EXTRA_LDFLAGS="-static -Wl,-Map=/work/maps/" mksquashfs unsquashfs
cd /
cp "$tree/squashfs-tools/mksquashfs" /work/stage/bin/mksquashfs
cp "$tree/squashfs-tools/unsquashfs" /work/stage/bin/unsquashfs
ln -s mksquashfs /work/stage/bin/sqfstar
ln -s unsquashfs /work/stage/bin/sqfscat
stage_check
b=/work/stage/bin
line=$($b/mksquashfs -version | head -n1)
case $line in "mksquashfs version $PKG_VERSION "*) ;; *) die "mksquashfs -version gives '$line'" ;; esac
mkdir -p /work/sq
echo x > /work/sq/f
$b/mksquashfs /work/sq /work/t.sqfs -comp lzo -noappend -quiet > /dev/null || die "mksquashfs has no LZO"
pack squashfs-tools /work/stage
linked dep:zlib dep:xz dep:lzo dep:lz4 dep:zstd
finish
