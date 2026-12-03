#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static libcap tools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of libcap and of each [[dep]]. /out/dist:
#   libcap-RELEASE-linux-ARCH.tar.gz  ./bin/capsh, ./bin/getcap, ./bin/setcap, ./bin/getpcaps
#   libcap-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   libcap-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start bash
pkg_source
apply_patches

# libcap: the static library libcap.a, then the tools with -static; no
# PAM module, no Go, no shared library. The patch adds --version to each
# tool. mkcapshdoc.sh (a bash script) writes the help text of capsh. GNU ld
# writes the map of each link to /work/maps/PROGRAM.map; capsh compiles
# and links in one step: -save-temps=obj keeps its objects for linked.txt.
set -- SHARED=no PAM_CAP=no GOLANG=no RAISE_SETFCAP=no COPTS="-O2"
make -C "$tree/libcap" -j"$(nproc)" "$@" libcap.a
make -C "$tree/progs" -j"$(nproc)" "$@" DYNAMIC=no LDFLAGS="-static -save-temps=obj -Wl,-Map=/work/maps/" LDFLAGS_SUFFIX= \
    getcap setcap getpcaps capsh
cd /
cp "$tree/progs/capsh" /work/stage/bin/capsh
cp "$tree/progs/getcap" /work/stage/bin/getcap
cp "$tree/progs/setcap" /work/stage/bin/setcap
cp "$tree/progs/getpcaps" /work/stage/bin/getpcaps
stage_check
b=/work/stage/bin
line=$($b/capsh --version | head -n1)
[ "$line" = "capsh (libcap) $PKG_VERSION" ] || die "capsh --version gives '$line'"
$b/capsh --print | grep -q '^Current:' || die "capsh --print fails"
pack libcap /work/stage
linked
finish
