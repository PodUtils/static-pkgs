#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh and pkglib2.sh set tree and deps.
# Build the static GNU xorriso in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkg_source_tarball of scripts/pkglib2.sh gets the source
# with no tag.
#
# Out: /out/source: the release tarball of GNU and its signature, and the
# source of each [[dep]]. /out/dist:
#   xorriso-RELEASE-linux-ARCH.tar.gz  ./bin/xorriso and its links
#   xorriso-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   xorriso-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_bzip2
dep_ncurses
dep_ac readline --with-curses CFLAGS="-O2 -fPIC"
dep_attr
dep_acl
# The test of configure links "$LIBS -lreadline", then "$LIBS -lreadline
# -lcurses". With the static libraries, tgetent is in libtinfow.a:
# libcurses.a is a script of GNU ld that takes libncursesw.a and
# libtinfow.a.
rm -f "$deps/ncurses/lib/libcurses.a"
echo 'INPUT(-lncursesw -ltinfow)' > "$deps/ncurses/lib/libcurses.a"

# xorriso: libburn, libisofs, libisoburn and libjte of the tarball in one
# program; zlib (zisofs), bzip2 (jigdo of libjte), ACL and xattr
# (libisofs), GNU readline (the dialog mode). libtool links the program
# fully static with -all-static; GNU ld writes the map of the link to
# /work/maps/xorriso.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --enable-zlib --enable-libbz2 \
    --enable-libacl --enable-xattr --enable-libreadline --enable-jtethreads \
    LIBS="$(pkgconf --static --libs libacl)" || ac_fail
for d in Xorriso_with_readlinE Libisofs_with_zliB Xorriso_with_libjtE LIBJTE_WITH_LIBBZ2 Libisofs_with_aaip_acL \
    Libisofs_with_aaip_xattR; do
    grep -q "^#define $d" config.h || die "configure gives no $d"
done
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
install -m 0755 "$tree/xorriso/xorriso" /work/stage/bin/xorriso
for l in xorrisofs osirrox xorrecord; do ln -s xorriso "/work/stage/bin/$l"; done
stage_check
b=/work/stage/bin
line=$($b/xorriso -version 2>&1 | head -n1)
case $line in *"xorriso $PKG_VERSION"*) say "$line" ;; *) die "xorriso -version gives '$line'" ;; esac
mkdir -p /work/iso/sub
echo hello > /work/iso/sub/a.txt
$b/xorrisofs -quiet -R -J -o /work/t.iso /work/iso || die "xorrisofs fails"
$b/xorriso -indev /work/t.iso -find / -name a.txt 2>&1 | grep -q a.txt || die "xorriso does not find the file"
pack xorriso /work/stage
linked dep:zlib dep:bzip2 dep:readline dep:ncurses dep:acl
finish
