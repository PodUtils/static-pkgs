#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static fuse-exfat in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkgs/fuse/fuse2lib.sh builds libfuse 2.
#
# Out: /out/source: the git archive of exfat, the patch, the tarball of
# libfuse and its signature. /out/dist:
#   fuse-exfat-RELEASE-linux-ARCH.tar.gz  ./bin/mount.exfat-fuse,
#                                       mkexfatfs, exfatfsck, dumpexfat,
#                                       exfatlabel, exfatattrib, and the
#                                       links mount.exfat, mkfs.exfat,
#                                       fsck.exfat
#   fuse-exfat-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   fuse-exfat-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/fuse/fuse2lib.sh, at /pkgs in the container.
. /pkgs/fuse/fuse2lib.sh

start autoconf automake
pkg_source

# The patches of pkg.toml (PKG_PATCHES), in order; each is a source asset.
for p in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
    (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p") || die "the patch $p does not apply"
    cp "/recipe/$p" "/out/source/$(basename "$p")"
    say "the patch $(basename "$p") applies"
done

export PKG_CONFIG="pkgconf --static"
dep_libfuse2 libfuse

# exfat: autoreconf makes configure of the git tree. With no fuse3.pc,
# configure takes libfuse 2 (fuse.pc). Each program links static; GNU ld
# writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
autoreconf -fi
./configure --prefix=/usr LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
make DESTDIR=/work/dst install
cd /
for p in mount.exfat-fuse mkexfatfs exfatfsck dumpexfat exfatlabel exfatattrib; do
    install -m 0755 "/work/dst/usr/sbin/$p" "/work/stage/bin/$p"
done
ln -s mount.exfat-fuse /work/stage/bin/mount.exfat
ln -s mkexfatfs /work/stage/bin/mkfs.exfat
ln -s exfatfsck /work/stage/bin/fsck.exfat
stage_check
b=/work/stage/bin
line=$($b/mount.exfat-fuse -V | head -n1)
[ "$line" = "FUSE exfat $PKG_VERSION (libfuse2)" ] || die "mount.exfat-fuse -V gives '$line'"
for p in mkexfatfs exfatfsck dumpexfat exfatlabel exfatattrib; do
    line=$($b/$p -V | head -n1)
    [ "$line" = "$p $PKG_VERSION" ] || die "$p -V gives '$line'"
done
truncate -s 64M /work/img
$b/mkfs.exfat -n TST /work/img > /dev/null
$b/fsck.exfat -n /work/img > /dev/null || die "exfatfsck finds faults in a new file system"
[ "$($b/exfatlabel /work/img)" = TST ] || die "exfatlabel does not read the label"
pack fuse-exfat /work/stage
linked dep:libfuse
finish
