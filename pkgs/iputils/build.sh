#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static iputils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of iputils and of each [[dep]]. /out/dist:
#   iputils-RELEASE-linux-ARCH.tar.gz  ./bin/ping, ./bin/arping, ./bin/tracepath, ./bin/clockdiff
#   iputils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   iputils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start meson
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libcap

# iputils: libcap (ping and clockdiff drop each capability that they do
# not use; find_library of meson reads LIBRARY_PATH, not LDFLAGS), no IDN
# (musl has no AI_IDN), no gettext, no manual pages. GNU ld writes the map
# of each link to /work/maps/PROGRAM.map.
export LIBRARY_PATH="$deps/libcap/lib"
meson setup /work/build "$tree" --prefix=/usr --buildtype=release --default-library=static \
    --prefer-static -DUSE_CAP=true -DUSE_IDN=false -DUSE_GETTEXT=false -DBUILD_MANS=false \
    -DBUILD_HTML_MANS=false -DSKIP_TESTS=true -DNO_SETCAP_OR_SUID=true \
    -Dc_args="-O2 $CPPFLAGS" -Dc_link_args="$LDFLAGS -static -Wl,-Map=/work/maps/"
ninja -C /work/build
cd /
cp "/work/build/ping/ping" /work/stage/bin/ping
cp "/work/build/arping" /work/stage/bin/arping
cp "/work/build/tracepath" /work/stage/bin/tracepath
cp "/work/build/clockdiff" /work/stage/bin/clockdiff
stage_check
b=/work/stage/bin
line=$($b/ping -V | head -n1)
case $line in *"iputils $PKG_VERSION"*) ;; *) die "ping -V gives '$line'" ;; esac
$b/ping -c 1 -W 5 127.0.0.1 | grep -q '1 received' || die "ping 127.0.0.1 fails"
pack iputils /work/stage
linked dep:libcap
finish
