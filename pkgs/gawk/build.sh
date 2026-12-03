#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU awk in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of gawk and of each [[dep]]. /out/dist:
#   gawk-RELEASE-linux-ARCH.tar.gz  ./bin/gawk, ./bin/awk
#   gawk-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   gawk-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_gmp
dep_ac mpfr --with-gmp="$deps/gmp" CFLAGS="-O2 -fPIC"
dep_ncurses
dep_ac readline --with-curses CFLAGS="-O2 -fPIC"
# The test of configure links -lreadline with "", -ltermcap, -lcurses or
# -lncurses. With the static libraries, tgetent is in libtinfow.a:
# libtermcap.a is a link to it.
ln -sf libtinfow.a "$deps/ncurses/lib/libtermcap.a"

# gawk: GMP and MPFR for -M, GNU readline for the debugger (with the
# terminfo library of ncurses), no dynamic extensions (a static program
# cannot load one), no NLS. GNU ld writes the map of the link to
# /work/maps/gawk.map.
cd "$tree"
./configure --prefix=/usr --disable-extensions --disable-nls --with-readline \
    --with-mpfr="$deps/mpfr" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
grep -q '^#define HAVE_LIBREADLINE 1' config.h || die "configure finds no sane readline"
make -j"$(nproc)"
cd /
cp "$tree/gawk" /work/stage/bin/gawk
ln -s gawk /work/stage/bin/awk
stage_check
b=/work/stage/bin
$b/gawk --version | head -n 3
line=$($b/gawk --version | head -n1)
case $line in "GNU Awk $PKG_VERSION"*) ;; *) die "gawk --version gives '$line'" ;; esac
[ "$(echo '3 4' | $b/gawk '{ print $1 * $2 }')" = 12 ] || die "gawk does not multiply"
pack gawk /work/stage
linked dep:gmp dep:mpfr dep:ncurses dep:readline
finish
