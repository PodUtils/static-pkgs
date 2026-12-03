#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static squashfs-tools-ng in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of squashfs-tools-ng and its signature,
# and the source of each [[dep]]. /out/dist:
#   squashfs-tools-ng-RELEASE-linux-ARCH.tar.gz  ./bin/gensquashfs,
#                                       rdsquashfs, sqfs2tar, tar2sqfs,
#                                       sqfsdiff
#   squashfs-tools-ng-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   squashfs-tools-ng-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

progs="gensquashfs rdsquashfs sqfs2tar tar2sqfs sqfsdiff"
start
pkg_source

# The patches of pkg.toml (PKG_PATCHES), in order; each is a source asset.
for p in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
    (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p") || die "the patch $p does not apply"
    cp "/recipe/$p" "/out/source/$(basename "$p")"
    say "the patch $(basename "$p") applies"
done
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_bzip2
dep_xz
dep_zstd
dep_lz4
# lzo 2.10 is older C: gnu17 (GCC 15 uses C23 by default).
dep_ac lzo CFLAGS="-O2 -fPIC -std=gnu17"

# squashfs-tools-ng: each compressor, the threads of the block
# compressor, no SELinux, no readline (only extras/ use it). libtool links
# each program fully static with -all-static (make, not configure). GNU
# ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --with-gzip --with-xz --with-lzo \
    --with-lz4 --with-zstd --with-bzip2 --without-selinux --with-pthread || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
for p in $progs; do
    install -m 0755 "$tree/$p" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in $progs; do
    line=$("$b/$p" --version 2>&1 | head -n1)
    [ "$line" = "$p (squashfs-tools-ng) $PKG_VERSION" ] || die "$p --version gives '$line'"
done
$b/gensquashfs --help > /work/help.txt
for z in gzip lzma lzo lz4 xz zstd; do
    grep -q "^[[:space:]]*$z" /work/help.txt || die "gensquashfs has no compressor $z"
done
mkdir -p /work/t/d
head -c 400000 /dev/urandom > /work/t/d/f
for z in gzip lzma lzo lz4 xz zstd; do
    rm -rf /work/x /work/a.sqfs
    $b/gensquashfs -q -c "$z" -D /work/t /work/a.sqfs
    $b/rdsquashfs -q -u / -p /work/x /work/a.sqfs
    cmp -s /work/x/d/f /work/t/d/f || die "gensquashfs -c $z does not round-trip"
done
# The patch bzip2-stream.patch: a tar with bzip2 of more than 256 KiB is
# complete, and tar2sqfs stops on a truncated stream.
$b/sqfs2tar --compressor bzip2 /work/a.sqfs > /work/a.tar.bz2
bzip2 -t /work/a.tar.bz2 || die "sqfs2tar --compressor bzip2 writes a truncated stream"
head -c 1000 /work/a.tar.bz2 > /work/cut.tar.bz2
if timeout 60 $b/tar2sqfs -q -f /work/cut.sqfs < /work/cut.tar.bz2; then
    die "tar2sqfs takes a truncated bzip2 stream"
fi
pack squashfs-tools-ng /work/stage
linked dep:zlib dep:xz dep:zstd dep:lz4 dep:lzo dep:bzip2
finish
