#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static rlwrap in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of rlwrap and of each [[dep]]. /out/dist:
#   rlwrap-RELEASE-linux-ARCH.tar.gz  ./bin/rlwrap
#   rlwrap-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   rlwrap-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ncurses
dep_ac readline --with-curses CFLAGS="-O2 -fPIC"

# rlwrap: GNU readline with the terminfo library of ncurses, multibyte
# input, the private readline variable for a tidy screen on a resize, the
# own pseudo-terminal code (no libptytty). GNU
# ld writes the map of the link to /work/maps/rlwrap.map.
cd "$tree"
./configure --prefix=/usr --enable-multibyte-aware --without-libptytty LIBS="-lreadline $(pkgconf --static --libs ncursesw)" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/rlwrap" /work/stage/bin/rlwrap
stage_check
b=/work/stage/bin
line=$($b/rlwrap --version | head -n1)
[ "$line" = "rlwrap $PKG_VERSION" ] || die "rlwrap --version gives '$line'"
pack rlwrap /work/stage
linked dep:ncurses dep:readline
finish
