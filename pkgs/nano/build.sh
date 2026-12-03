#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU nano in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of nano and of each [[dep]]. /out/dist:
#   nano-RELEASE-linux-ARCH.tar.gz  ./bin/nano, ./bin/rnano
#   nano-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   nano-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ncurses

# nano: ncurses (wide), UTF-8, each feature of a normal build (colors and
# syntax files, the file browser, justify, the linter, the formatter, the
# speller, the mouse, histories, multiple buffers), no libmagic, no NLS.
# GNU ld writes the map of the link to /work/maps/nano.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-nls --enable-utf8 --disable-libmagic \
    LIBS="$(pkgconf --static --libs ncursesw)" LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" ||
    ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/nano" /work/stage/bin/nano
ln -s nano /work/stage/bin/rnano
stage_check
b=/work/stage/bin
line=$($b/nano --version | head -n1)
case $line in *"GNU nano, version $PKG_VERSION"*) ;; *) die "nano --version gives '$line'" ;; esac
$b/nano --help | grep -q -- '--syntax' || die "nano has no syntax highlighting"
pack nano /work/stage
linked dep:ncurses
finish
