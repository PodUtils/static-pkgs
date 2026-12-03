#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static programs of libarchive in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of libarchive and its signature, and the
# source of each [[dep]]. /out/dist:
#   libarchive-RELEASE-linux-ARCH.tar.gz  ./bin/bsdtar, bsdcpio, bsdcat,
#                                       bsdunzip
#   libarchive-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   libarchive-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_bzip2
dep_xz
dep_zstd
dep_lz4
dep_openssl
dep_expat
dep_attr
dep_acl

# libarchive: each program static, with each compression library, the
# digests of OpenSSL, expat to read xar, the ACLs of libacl and the extended
# attributes of Linux, iconv of musl. No lzo2, libxml2 or libb2 (the
# built-in BLAKE2 of libarchive). GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --enable-bsdtar=static \
    --enable-bsdcpio=static --enable-bsdcat=static --enable-bsdunzip=static --with-zlib \
    --with-bz2lib --with-lzma --with-zstd --with-lz4 --with-openssl --with-expat --without-xml2 \
    --without-lzo2 --without-libb2 --without-mbedtls --without-nettle --enable-acl --enable-xattr \
    LIBS="$(pkgconf --static --libs libacl openssl expat)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
for p in bsdtar bsdcpio bsdcat bsdunzip; do
    cp "$tree/$p" /work/stage/bin/
done
stage_check
b=/work/stage/bin
$b/bsdtar --version
line=$($b/bsdtar --version)
case $line in "bsdtar $PKG_VERSION - libarchive $PKG_VERSION "*) ;; *) die "bsdtar --version gives '$line'" ;; esac
for f in zlib liblzma bz2lib liblz4 libzstd; do
    case $line in *" $f/"*) ;; *) die "bsdtar has no $f" ;; esac
done
mkdir -p /work/t/d
head -c 100000 /dev/urandom > /work/t/d/f
for z in -z -j -J --lzma --zstd --lz4; do
    $b/bsdtar -C /work/t $z -cf /work/a.tar d
    $b/bsdtar -xOf /work/a.tar d/f | cmp -s - /work/t/d/f || die "bsdtar $z does not round-trip"
done
$b/bsdtar -C /work/t --format=7zip -cf /work/a.7z d
$b/bsdtar -xOf /work/a.7z d/f | cmp -s - /work/t/d/f || die "bsdtar does not round-trip 7zip"
pack libarchive /work/stage
linked dep:zlib dep:bzip2 dep:xz dep:zstd dep:lz4 dep:acl
finish
