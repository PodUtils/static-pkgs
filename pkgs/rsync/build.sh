#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static rsync in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of rsync and of each [[dep]]. /out/dist:
#   rsync-RELEASE-linux-ARCH.tar.gz  ./bin/rsync
#   rsync-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   rsync-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_openssl
dep_source xxhash
make -C "$dir" -j"$(nproc)" libxxhash.a CFLAGS="-O2 -fPIC"
mkdir -p "$deps/xxhash/lib" "$deps/xxhash/include"
cp "$dir/libxxhash.a" "$deps/xxhash/lib/"
cp "$dir/xxhash.h" "$deps/xxhash/include/"
dep_use xxhash
dep_zstd
dep_lz4
dep_attr
dep_acl

# rsync: the digests of OpenSSL and xxhash, the compressions zstd, lz4 and
# zlib (built in), the built-in popt, ACLs and extended attributes, iconv
# of musl. GNU ld writes the map of the link to /work/maps/rsync.map.
cd "$tree"
./configure --prefix=/usr --enable-openssl --enable-xxhash --enable-zstd --enable-lz4 \
    --enable-acl-support --enable-xattr-support --with-included-popt --with-included-zlib --disable-idn \
    --disable-md2man LIBS="$(pkgconf --static --libs libacl openssl)" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/rsync" /work/stage/bin/rsync
stage_check
b=/work/stage/bin
line=$($b/rsync --version | head -n1)
case $line in "rsync  version $PKG_VERSION "*) ;; *) die "rsync --version gives '$line'" ;; esac
for f in xxh128 zstd lz4 ACLs xattrs openssl-crypto; do
    $b/rsync --version | grep -q -- "$f" || die "rsync has no $f"
done
pack rsync /work/stage
linked dep:openssl dep:xxhash dep:zstd dep:lz4 dep:acl
finish
