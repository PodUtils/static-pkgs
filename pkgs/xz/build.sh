#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static XZ Utils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of xz and its signature. /out/dist:
#   xz-RELEASE-linux-ARCH.tar.gz        ./bin/xz, xzdec, lzmadec, lzmainfo,
#                                       and the links unxz, xzcat, lzma,
#                                       unlzma, lzcat to xz
#   xz-RELEASE-linux-ARCH.linked.txt    each input file of the links
#   xz-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
# The release script of xz writes ChangeLog of the tarball from the log
# of git; the commit has a short ChangeLog that points to the log.
TREE_DIFF_OK=ChangeLog
pkg_source

# xz: liblzma in each program, the threads of POSIX, no scripts (GPL),
# no NLS. GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --disable-scripts --disable-doc \
    --disable-nls --enable-threads=posix LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)" LDFLAGS="-all-static -Wl,-Map=/work/maps/"
make DESTDIR=/work/dst install
cd /
for p in xz xzdec lzmadec lzmainfo; do
    cp "/work/dst/usr/bin/$p" /work/stage/bin/
done
for l in unxz xzcat lzma unlzma lzcat; do
    ln -s xz "/work/stage/bin/$l"
done
stage_check
b=/work/stage/bin
line=$($b/xz --version | head -n1)
[ "$line" = "xz (XZ Utils) $PKG_VERSION" ] || die "xz --version gives '$line'"
head -c 1000000 /dev/urandom > /work/f
$b/xz -T2 -9 -k /work/f
$b/xzcat /work/f.xz | cmp -s - /work/f || die "xzcat does not give the input of xz"
$b/xzdec /work/f.xz | cmp -s - /work/f || die "xzdec does not give the input of xz"
$b/lzma -c /work/f | $b/lzcat | cmp -s - /work/f || die "lzma and lzcat do not round-trip"
pack xz /work/stage
linked
finish
