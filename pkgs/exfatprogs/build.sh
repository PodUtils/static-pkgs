#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static exfatprogs in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of exfatprogs and its signature, the
# tarball of util-linux and its signature. /out/dist:
#   exfatprogs-RELEASE-linux-ARCH.tar.gz  ./bin/PROGRAM for each program
#   exfatprogs-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   exfatprogs-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

progs="mkfs.exfat fsck.exfat tune.exfat exfatlabel dump.exfat exfat2img lsdosattr chdosattr"
# musl-fts (BSD-3-Clause): fts for lsdosattr and chdosattr.
start musl-fts-dev
pkg_source
export PKG_CONFIG="pkgconf --static"
# util-linux: libblkid only (the probe of the file systems of mkfs.exfat).
dep_ac util-linux --disable-all-programs --enable-libblkid --disable-nls --disable-bash-completion \
    --disable-asciidoc --without-python --without-systemd --without-udev --without-tinfo \
    --without-ncurses --without-readline CFLAGS="-O2 -fPIC"
[ -f "$deps/util-linux/lib/libblkid.a" ] || die "no static libblkid.a"

# exfatprogs: libtool links each program fully static with -all-static
# (make, not configure: the tests of configure run gcc with no libtool).
# GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static || ac_fail
grep -q '^#define HAVE_BLKID 1' config.h || die "configure finds no libblkid of util-linux"
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make DESTDIR=/work/dst install
cd /
for p in $progs; do
    f=$(find /work/dst -type f -name "$p" | head -n1)
    [ -n "$f" ] || die "no program $p"
    install -m 0755 "$f" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in $progs; do
    line=$("$b/$p" -V 2>&1 | head -n1)
    case $line in "exfatprogs version : $PKG_VERSION "*) ;; *) die "$p -V gives '$line'" ;; esac
done
truncate -s 64M /work/img
$b/mkfs.exfat -L TST /work/img > /dev/null
$b/fsck.exfat -n /work/img > /dev/null || die "fsck.exfat finds faults in a new file system"
$b/exfatlabel /work/img | grep -q 'TST' || die "exfatlabel does not read the label"
pack exfatprogs /work/stage
linked dep:util-linux
finish
