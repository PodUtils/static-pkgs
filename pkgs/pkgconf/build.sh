#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static pkgconf in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of pkgconf and of each [[dep]]. /out/dist:
#   pkgconf-RELEASE-linux-ARCH.tar.gz  ./bin/pkgconf, ./bin/pkg-config
#   pkgconf-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   pkgconf-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start openssh-keygen
pkg_source

# pkgconf: static, libpkgconf in the program. The search path of a usual
# Linux host: /usr/lib/pkgconfig, /usr/share/pkgconfig and
# /usr/local/lib/pkgconfig (PKG_CONFIG_PATH and PKG_CONFIG_LIBDIR add or
# change it). GNU ld writes the map of the link to /work/maps/pkgconf.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static \
    --with-pkg-config-dir=/usr/local/lib/pkgconfig:/usr/local/share/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig \
    --with-system-libdir=/lib:/usr/lib --with-system-includedir=/usr/include || ac_fail
make -j"$(nproc)" LDFLAGS="-all-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/pkgconf" /work/stage/bin/pkgconf
ln -s pkgconf /work/stage/bin/pkg-config
stage_check
b=/work/stage/bin
[ "$($b/pkgconf --version)" = "$PKG_VERSION" ] || die "pkgconf --version is not $PKG_VERSION"
mkdir -p /work/pc
printf 'Name: t\nDescription: t\nVersion: 1.2\nCflags: -I/x\nLibs: -L/y -lt\n' > /work/pc/t.pc
[ "$(PKG_CONFIG_PATH=/work/pc $b/pkg-config --cflags --libs t)" = "-I/x -L/y -lt" ] || die "pkg-config fails"
pack pkgconf /work/stage
linked
finish
