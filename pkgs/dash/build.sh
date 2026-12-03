#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static dash in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of dash and of each [[dep]]. /out/dist:
#   dash-RELEASE-linux-ARCH.tar.gz  ./bin/dash
#   dash-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   dash-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start autoconf automake
pkg_source
apply_patches
export PKG_CONFIG="pkgconf --static"
dep_ncurses
dep_ac libedit CFLAGS="-O2 -fPIC"

# dash: autogen.sh makes configure (the git archive has none); libedit for the interactive shell (set -o vi, set -o emacs, the
# history), the patch for --version. GNU ld writes the map of the link to
# /work/maps/dash.map.
cd "$tree"
./autogen.sh
./configure --prefix=/usr --with-libedit LIBS="$(pkgconf --static --libs libedit)" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/dash" /work/stage/bin/dash
stage_check
b=/work/stage/bin
line=$($b/dash --version | head -n1)
[ "$line" = "dash $PKG_VERSION" ] || die "dash --version gives '$line'"
[ "$($b/dash -c 'x=4; echo $((x * 3))')" = 12 ] || die "dash fails"
pack dash /work/stage
linked dep:ncurses dep:libedit
finish
