#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static libcap-ng tools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of libcap-ng and of each [[dep]]. /out/dist:
#   libcap-ng-RELEASE-linux-ARCH.tar.gz  ./bin/pscap, ./bin/netcap, ./bin/filecap, ./bin/captest
#   libcap-ng-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   libcap-ng-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start autoconf automake libtool
pkg_source
apply_patches

# libcap-ng: the git archive has no configure and no NEWS: touch and
# autoreconf make them. The static library in each tool, the advanced
# mode of netcap (sock_diag), captest (a deprecated tool), no cap-audit
# (it needs libbpf and clang), no Python binding. The patch adds
# --version to each tool. libtool links with -all-static; GNU ld writes the
# map of each link to /work/maps/PROGRAM.map.
cd "$tree"
touch NEWS README AUTHORS ChangeLog
autoreconf -fi
./configure --prefix=/usr --disable-shared --enable-static --without-python3 --enable-deprecated \
    --disable-cap-audit || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/utils/pscap" /work/stage/bin/pscap
cp "$tree/utils/netcap" /work/stage/bin/netcap
cp "$tree/utils/filecap" /work/stage/bin/filecap
cp "$tree/utils/captest" /work/stage/bin/captest
stage_check
b=/work/stage/bin
line=$($b/pscap --version | head -n1)
[ "$line" = "pscap (libcap-ng) $PKG_VERSION" ] || die "pscap --version gives '$line'"
$b/captest --text | grep -q 'Effective' || die "captest fails"
pack libcap-ng /work/stage
linked
finish
