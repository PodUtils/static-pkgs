#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static xdotool in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkgs/xclip/xlib.sh builds the X11 stack.
#
# Out: /out/source: the git archive of xdotool and the tarball and the
# signature of each [[dep]]. /out/dist:
#   xdotool-RELEASE-linux-ARCH.tar.gz   ./bin/xdotool
#   xdotool-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   xdotool-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/xclip/xlib.sh, at /pkgs in the container.
. /pkgs/xclip/xlib.sh

# shellcheck disable=SC2086 # XLIB_APK is a list of words.
start $XLIB_APK
pkg_source
export PKG_CONFIG="pkgconf --static"
xlib_dep libxau libxdmcp libxfixes libxinerama

# xdotool: the target xdotool.static of upstream (no libxdo.so). The
# libraries of X come from pkg-config --static. GNU ld writes the map to
# /work/maps/xdotool.map.
CFLAGS="-O2" make -C "$tree" -j"$(nproc)" xdotool.static \
    INC="$(pkgconf --cflags x11 xtst xinerama xkbcommon)" \
    XDOTOOL_LIBS="$(pkgconf --static --libs x11)" \
    LIBXDO_LIBS="$(pkgconf --static --libs x11 xtst xinerama xkbcommon)" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/xdotool.map"
install -m 0755 "$tree/xdotool.static" /work/stage/bin/xdotool
stage_check
line=$(/work/stage/bin/xdotool version 2>&1 | head -n1)
[ "$line" = "xdotool version $PKG_VERSION" ] || die "xdotool version gives '$line'"
pack xdotool /work/stage
linked dep:libxinerama dep:libxau
finish
