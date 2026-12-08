#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static squashfuse in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkgs/fuse3/fuselib.sh builds libfuse3.
#
# Out: /out/source: the tarball of squashfuse and the source of each
# [[dep]]. /out/dist:
#   squashfuse-RELEASE-linux-ARCH.tar.gz  ./bin/squashfuse, ./bin/squashfuse_ll
#   squashfuse-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   squashfuse-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/fuse3/fuselib.sh, at /pkgs in the container.
. /pkgs/fuse3/fuselib.sh

start meson samurai openssl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libfuse3 libfuse
dep_zlib
dep_xz
dep_ac lzo CFLAGS="-O2 -fPIC"
dep_lz4
dep_zstd

# squashfuse: the high-level (squashfuse) and the low-level
# (squashfuse_ll, the one that Apptainer runs first) programs with
# libfuse 3, more than one thread in squashfuse_ll, each decompressor, no
# shared library, no demo programs. The links are static (-all-static of
# libtool); GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --disable-demo --enable-multithreading \
    > /work/configure.out || ac_fail
cat /work/configure.out
grep -qx 'Compression support ....... : ZLIB XZ LZO LZ4 ZSTD' /work/configure.out ||
    die "configure does not find each decompressor"
grep -q '^#define FUSE_USE_VERSION 3' config.h || die "configure does not find libfuse 3"
make -j"$(nproc)" squashfuse squashfuse_ll LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
for p in squashfuse squashfuse_ll; do
    install -m 0755 "$tree/$p" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in squashfuse squashfuse_ll; do
    line=$($b/$p --help 2>&1 | head -n1) || true
    case $line in "squashfuse $PKG_VERSION "*) ;; *) die "$p --help gives '$line'" ;; esac
done
$b/squashfuse_ll --help 2>&1 | grep -q -- '-o uid=N' || die "squashfuse_ll has no option uid"
pack squashfuse /work/stage
linked dep:libfuse dep:zlib dep:xz dep:lzo dep:lz4 dep:zstd
finish
