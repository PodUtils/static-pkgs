#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU gettext tools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of gettext and of each [[dep]]. /out/dist:
#   gettext-RELEASE-linux-ARCH.tar.gz  ./bin/gettext, ./bin/ngettext, ./bin/printf_gettext, ./bin/printf_ngettext, ./bin/envsubst, ./bin/msgattrib, ./bin/msgcat, ./bin/msgcmp, ./bin/msgcomm, ./bin/msgconv, ./bin/msgen, ./bin/msgexec, ./bin/msgfilter, ./bin/msgfmt, ./bin/msggrep, ./bin/msginit, ./bin/msgmerge, ./bin/msgpre, ./bin/msgunfmt, ./bin/msguniq, ./bin/recode-sr-latin, ./bin/xgettext
#   gettext-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   gettext-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source

# gettext: each program of gettext-tools and gettext-runtime, the
# included libxml2, libunistring and libtextstyle, the functions of libintl
# of musl, threads, ACLs off, no Java, no C#, no Emacs mode, no curses
# (libtextstyle has its own terminal code), no NLS. libtool links with
# -all-static; GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --disable-nls --disable-java \
    --disable-csharp --without-emacs --without-git --without-cvs --disable-openmp --disable-acl \
    --disable-curses --with-included-libxml --with-included-libunistring || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make install DESTDIR=/work/inst LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
ls -l /work/inst/usr/bin
cd /
cp "/work/inst/usr/bin/gettext" /work/stage/bin/gettext
cp "/work/inst/usr/bin/ngettext" /work/stage/bin/ngettext
cp "/work/inst/usr/bin/printf_gettext" /work/stage/bin/printf_gettext
cp "/work/inst/usr/bin/printf_ngettext" /work/stage/bin/printf_ngettext
cp "/work/inst/usr/bin/envsubst" /work/stage/bin/envsubst
cp "/work/inst/usr/bin/msgattrib" /work/stage/bin/msgattrib
cp "/work/inst/usr/bin/msgcat" /work/stage/bin/msgcat
cp "/work/inst/usr/bin/msgcmp" /work/stage/bin/msgcmp
cp "/work/inst/usr/bin/msgcomm" /work/stage/bin/msgcomm
cp "/work/inst/usr/bin/msgconv" /work/stage/bin/msgconv
cp "/work/inst/usr/bin/msgen" /work/stage/bin/msgen
cp "/work/inst/usr/bin/msgexec" /work/stage/bin/msgexec
cp "/work/inst/usr/bin/msgfilter" /work/stage/bin/msgfilter
cp "/work/inst/usr/bin/msgfmt" /work/stage/bin/msgfmt
cp "/work/inst/usr/bin/msggrep" /work/stage/bin/msggrep
cp "/work/inst/usr/bin/msginit" /work/stage/bin/msginit
cp "/work/inst/usr/bin/msgmerge" /work/stage/bin/msgmerge
cp "/work/inst/usr/bin/msgpre" /work/stage/bin/msgpre
cp "/work/inst/usr/bin/msgunfmt" /work/stage/bin/msgunfmt
cp "/work/inst/usr/bin/msguniq" /work/stage/bin/msguniq
cp "/work/inst/usr/bin/recode-sr-latin" /work/stage/bin/recode-sr-latin
cp "/work/inst/usr/bin/xgettext" /work/stage/bin/xgettext
stage_check
b=/work/stage/bin
line=$($b/msgfmt --version | head -n1)
[ "$line" = "msgfmt (GNU gettext-tools) $PKG_VERSION" ] || die "msgfmt --version gives '$line'"
pack gettext /work/stage
linked
finish
