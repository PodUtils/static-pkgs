#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static archivemount (archivemount-ng) in the pinned Alpine
# container (scripts/build.sh starts it). scripts/pkglib.sh has the
# common functions; pkgs/fuse3/fuselib.sh builds libfuse3.
#
# Out: /out/source: the signed tarball of archivemount-ng and the source
# of each [[dep]]. /out/dist:
#   archivemount-RELEASE-linux-ARCH.tar.gz  ./bin/archivemount
#   archivemount-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   archivemount-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/fuse3/fuselib.sh, at /pkgs in the container.
. /pkgs/fuse3/fuselib.sh

# g++: archivemount is C++. meson, samurai: libfuse. openssl: the check
# of the signature of signify of libfuse.
start g++ meson samurai openssl
pkg_source
upver=1c
[ "$(basename "$PKG_SOURCE_TARBALL")" = "archivemount_$upver.orig.tar.gz" ] || die "the tarball is not of the version $upver"
export PKG_CONFIG="pkgconf --static"
dep_libfuse3 libfuse
dep_zlib
dep_bzip2
dep_xz
dep_zstd
dep_lz4
# libarchive: the library only, each format with zlib, bzip2, xz, zstd and
# lz4, iconv of musl. No OpenSSL (no encrypted zip and 7z), no XML (no
# xar), no ACL and no extended attributes (archivemount does not give
# them).
dep_ac libarchive --disable-bsdtar --disable-bsdcpio --disable-bsdcat --disable-bsdunzip \
    --disable-acl --disable-xattr --with-zlib --with-bz2lib --with-lzma --with-zstd --with-lz4 \
    --without-lzo2 --without-libb2 --without-openssl --without-mbedtls --without-nettle \
    --without-xml2 --without-expat CFLAGS="-O2 -fPIC"

# archivemount: the Makefile of upstream compiles archivemount.o, with
# the version 1c of upstream (VERSION: git describe needs the git tree)
# and libfuse 3 (FUSES). Its rule compiles and links in one step, and the
# map of GNU ld then names a temporary object: the link is a second step
# here, static; GNU ld writes the map to /work/maps/archivemount.map.
make -C "$tree" archivemount.o VERSION="$upver" FUSES=fuse3 PKG_CONFIG="pkgconf --static"
cd "$tree"
# shellcheck disable=SC2046,SC2086 # LDFLAGS and the words of pkgconf are flags.
g++ $LDFLAGS -static -Wl,-Map=/work/maps/archivemount.map -o archivemount archivemount.o \
    $(pkgconf --static --libs libarchive fuse3)
cd /
install -m 0755 "$tree/archivemount" /work/stage/bin/archivemount
stage_check
b=/work/stage/bin
# The text of the version is on stdout; libfuse writes the error of a
# missing fusermount3 to stderr.
$b/archivemount --version > /work/v.txt 2> /dev/null || true
cat /work/v.txt
grep -qx "archivemount version $upver" /work/v.txt || die "archivemount --version gives no version $upver"
grep -q "^libarchive $(dep_get libarchive version) " /work/v.txt || die "archivemount does not link libarchive $(dep_get libarchive version)"
for f in zlib liblzma bz2lib liblz4 libzstd; do
    grep -q " $f/" /work/v.txt || die "the libarchive of archivemount has no $f"
done
grep -qx "FUSE library version $(dep_get libfuse version)" /work/v.txt ||
    die "archivemount does not link libfuse $(dep_get libfuse version)"
pack archivemount /work/stage
linked dep:libfuse dep:libarchive dep:zlib dep:bzip2 dep:xz dep:zstd dep:lz4
finish
