#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static e2fsprogs in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkgs/fuse3/fuselib.sh builds libfuse3 (for fuse2fs).
#
# Out: /out/source: the tarball of e2fsprogs and its signature, the
# tarball of libfuse. /out/dist:
#   e2fsprogs-RELEASE-linux-ARCH.tar.gz  ./bin/PROGRAM for each program;
#                                       a second name of a program (mkfs.ext4,
#                                       fsck.ext4, e2label, ...) is a link
#   e2fsprogs-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   e2fsprogs-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/fuse3/fuselib.sh, at /pkgs in the container.
. /pkgs/fuse3/fuselib.sh

start meson samurai openssl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libfuse3 libfuse

# e2fsprogs: its own libblkid and libuuid (no util-linux), no NLS,
# fuse2fs with libfuse 3 (the helper of Apptainer), no systemd units. The configuration /etc/mke2fs.conf
# and /etc/e2fsck.conf: the built-in defaults when they are missing. GNU
# ld writes the map of each link to /work/maps/PROGRAM.map.
# lseek64: musl (1.2.4 and later) has the macro of _LARGEFILE64_SOURCE and
# no symbol, so configure does not find it; on a 32-bit host other than
# i386, lib/blkid/llseek.c then needs _syscall5, which musl does not have.
# Reproduce: build e2fsprogs 1.47.4 in the Alpine image of linux/arm/v7.
cd "$tree"
./configure --prefix=/usr --sbindir=/usr/sbin --enable-libblkid --enable-libuuid --disable-nls \
    --enable-fuse2fs --disable-elf-shlibs --without-udev-rules-dir --without-crond-dir \
    --without-systemd-unit-dir ac_cv_func_lseek64=yes CPPFLAGS=-D_LARGEFILE64_SOURCE \
    LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
make DESTDIR=/work/dst install
cd /
# A program with more names (hard links): one file and a link for each
# other name. /work/inodes.txt: INODE NAME of each file of the stage.
find /work/dst -type f | sort > /work/progs.txt
: > /work/inodes.txt
while read -r f; do
    [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
    i=$(stat -c %i "$f")
    first=$(awk -v i="$i" '$1 == i { print $2; exit }' /work/inodes.txt)
    if [ -z "$first" ]; then
        # The file takes the name of the link that wrote a map.
        first=${f##*/}
        find /work/dst -inum "$i" > /work/names.txt
        while read -r g; do
            [ ! -f "/work/maps/${g##*/}.map" ] || first=${g##*/}
        done < /work/names.txt
        cp "$f" "/work/stage/bin/$first"
        echo "$i $first" >> /work/inodes.txt
    fi
    [ "${f##*/}" = "$first" ] || ln -s "$first" "/work/stage/bin/${f##*/}"
done < /work/progs.txt
stage_check
b=/work/stage/bin
for p in mke2fs mkfs.ext3 mkfs.ext4 e2fsck fsck.ext4 tune2fs e2label resize2fs debugfs dumpe2fs chattr \
    lsattr filefrag e2image badblocks fuse2fs; do
    [ -e "$b/$p" ] || die "no program $p"
done
line=$($b/mke2fs -V 2>&1 | head -n1)
case $line in "mke2fs $PKG_VERSION "*) ;; *) die "mke2fs -V gives '$line'" ;; esac
line=$($b/fuse2fs --version 2>&1 | head -n1) || true
case $line in "fuse2fs $PKG_VERSION "*) ;; *) die "fuse2fs --version gives '$line'" ;; esac
$b/fuse2fs --version 2>&1 | grep -qx "FUSE library version $(dep_get libfuse version)" ||
    die "fuse2fs does not link libfuse $(dep_get libfuse version)"
$b/mkfs.ext4 -q -F /work/img 8M
$b/e2fsck -fn /work/img > /dev/null || die "e2fsck finds faults in a new file system"
echo hi > /work/f
$b/debugfs -w -R "write /work/f f" /work/img > /dev/null 2>&1
[ "$($b/debugfs -R 'cat f' /work/img 2> /dev/null)" = hi ] || die "debugfs does not write a file"
$b/resize2fs /work/img 16M > /dev/null 2>&1 || die "resize2fs fails"
pack e2fsprogs /work/stage
linked dep:libfuse
finish
