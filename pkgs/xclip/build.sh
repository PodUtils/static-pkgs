#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static xclip in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; xlib.sh builds the X11 stack.
#
# Out: /out/source: the git archive of xclip and the tarball and the
# signature of each [[dep]]. /out/dist:
#   xclip-RELEASE-linux-ARCH.tar.gz     ./bin/xclip, xclip-copyfile,
#                                       xclip-cutfile, xclip-pastefile
#   xclip-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   xclip-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # xlib.sh of this directory, at /recipe.
. /recipe/xlib.sh

# shellcheck disable=SC2086 # XLIB_APK is a list of words.
start autoconf automake $XLIB_APK
pkg_source
export PKG_CONFIG="pkgconf --static"
xlib_dep libxau libxdmcp libsm libxt libxmu

# xclip: bootstrap (autoreconf) makes configure of the git tree. The
# libraries of X come from pkg-config (--static), in CFLAGS and LIBS (the
# Makefile of xclip takes no CPPFLAGS); the link is static.
# GNU ld writes the map to /work/maps/xclip.map.
cd "$tree"
autoreconf -fi
./configure --prefix=/usr CFLAGS="-O2 $(pkgconf --cflags xmu xt x11)" \
    LIBS="$(pkgconf --static --libs xmu xt x11)" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
install -m 0755 "$tree/xclip" /work/stage/bin/xclip
for s in xclip-copyfile xclip-cutfile xclip-pastefile; do
    install -m 0755 "$tree/$s" "/work/stage/bin/$s"
done
stage_check
line=$(/work/stage/bin/xclip -version 2>&1 | head -n1)
[ "$line" = "xclip version $PKG_VERSION" ] || die "xclip -version gives '$line'"
pack xclip /work/stage
linked dep:libxmu dep:libxt dep:libxau
finish
