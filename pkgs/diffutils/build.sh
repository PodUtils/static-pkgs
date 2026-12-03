#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU diffutils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of diffutils and of each [[dep]]. /out/dist:
#   diffutils-RELEASE-linux-ARCH.tar.gz  ./bin/diff, ./bin/cmp, ./bin/diff3, ./bin/sdiff
#   diffutils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   diffutils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# diffutils: no NLS. diff3 and sdiff run diff of PATH (--diff-program
# changes it). GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-nls LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/diff" /work/stage/bin/diff
cp "$tree/src/cmp" /work/stage/bin/cmp
cp "$tree/src/diff3" /work/stage/bin/diff3
cp "$tree/src/sdiff" /work/stage/bin/sdiff
stage_check
b=/work/stage/bin
for p in diff cmp diff3 sdiff; do
    line=$($b/$p --version | head -n1)
    [ "$line" = "$p (GNU diffutils) $PKG_VERSION" ] || die "$p --version gives '$line'"
done
printf 'a\nb\n' > /work/f
printf 'a\nc\n' > /work/g
$b/diff -u /work/f /work/g | grep -q '^+c$' || die "diff -u gives no change"
pack diffutils /work/stage
linked
finish
