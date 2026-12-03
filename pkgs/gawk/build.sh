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

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_gmp
dep_ac mpfr --with-gmp="$deps/gmp" CFLAGS="-O2 -fPIC"

# gawk: GMP and MPFR for -M; no readline (the static test of configure
# fails: the debugger reads plain lines), no dynamic extensions (a static program cannot load one), no NLS. GNU ld
# writes the map of the link to /work/maps/gawk.map.
cd "$tree"
./configure --prefix=/usr --disable-extensions --disable-nls --without-readline \
    --with-mpfr="$deps/mpfr" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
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
linked dep:gmp dep:mpfr
finish
