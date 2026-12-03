#!/bin/sh
# shellcheck disable=SC2154 # pkglib2.sh sets tree.
# Build the static GNU mtools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkg_source_tarball of scripts/pkglib2.sh gets the source
# with no tag.
#
# Out: /out/source: the release tarball of GNU and its signature.
# /out/dist:
#   mtools-RELEASE-linux-ARCH.tar.gz  ./bin/mtools, its links, ./bin/mkmanifest
#   mtools-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   mtools-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source

# configure and make, as nixpkgs (pkgsStatic.mtools) of soarpkgs: no
# floppyd (it needs X11). The iconv of musl converts the code pages.
# GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-floppyd --enable-xdf --without-x \
    LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)" mtools mkmanifest
# The multi-call binary mtools takes its tool from argv[0]: install-links
# makes a symbolic link to mtools for each tool (LINKS of Makefile).
make DESTDIR=/work/dst install-links
cd /
install -m 0755 /work/dst/usr/bin/mtools /work/stage/bin/mtools
install -m 0755 "$tree/mkmanifest" /work/stage/bin/mkmanifest
for f in /work/dst/usr/bin/*; do
    n=${f##*/}
    [ "$n" = mtools ] && continue
    [ "$(readlink "$f")" = mtools ] || die "$f is not a link to mtools"
    ln -s mtools "/work/stage/bin/$n"
done
stage_check
b=/work/stage/bin
say "$(find $b -type l | wc -l) links to mtools"
line=$($b/mcopy --version | head -n1)
[ "$line" = "mcopy (GNU mtools) $PKG_VERSION" ] || die "mcopy --version gives '$line'"
$b/mformat -C -f 1440 -i /work/fd.img :: || die "mformat fails"
echo hello > /work/hello.txt
$b/mcopy -i /work/fd.img /work/hello.txt ::/HELLO.TXT || die "mcopy fails"
[ "$($b/mtype -i /work/fd.img ::/HELLO.TXT)" = hello ] || die "mtype does not give the file"
pack mtools /work/stage
linked
finish
