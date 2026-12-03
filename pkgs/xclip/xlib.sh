# shellcheck disable=SC2154 # pkglib.sh sets deps.
# The static X11 stack of the build.sh of xclip and xdotool. They source
# /scripts/pkglib.sh, then this file (/recipe/xlib.sh or
# /pkgs/xclip/xlib.sh).
#
# Alpine has the static archives of libX11, libxcb, libXext, libXi,
# libXtst, libICE and libxkbcommon (MIT or X11: the packages *-static).
# It has no static libXau, libXdmcp, libSM, libXt, libXmu, libXfixes or
# libXinerama: xlib_dep builds them from the pinned tarballs of [[dep]].

# The packages of Alpine of the X11 stack (the words for start).
# shellcheck disable=SC2034 # the build.sh that sources this file reads it.
XLIB_APK="libx11-dev libx11-static libxcb-dev libxcb-static libxext-dev libxext-static libxi-dev
libxi-static libxtst-dev libxtst-static libice-dev libice-static libxkbcommon-dev
libxkbcommon-static xorgproto xtrans"

# Build the static library of each [[dep]] NAME of X.Org, in the order of
# the words (a library needs the ones before it), with no documents.
xlib_dep() {
    for x_name in "$@"; do
        case $x_name in
            libsm) set -- --without-libuuid ;;
            libxt) set -- --disable-specs --without-xfile-search-path ;;
            *) set -- ;;
        esac
        dep_ac "$x_name" --disable-docs --without-xmlto --without-fop --disable-malloc0returnsnull \
            "$@" CFLAGS="-O2 -fPIC"
    done
}
