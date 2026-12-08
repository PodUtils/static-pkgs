#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree.
# Build the static C tools of moreutils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the git archive of the commit and the patches. /out/dist:
#   moreutils-RELEASE-linux-ARCH.tar.gz  ./bin/TOOL for each C tool
#   moreutils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   moreutils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

# The C tools. The Perl tools (chronic, combine, ts, vidir, vipe, zrun)
# are scripts for perl: no static binary.
bins="errno ifdata ifne isutf8 lckdo mispipe parallel pee sponge"

start
pkg_source
apply_patches

# make compiles each object first, so that the map of GNU ld names a file
# of the tree, not a temporary object. LDFLAGS goes to the make of
# is_utf8/ too. GNU ld writes the map of each link to /work/maps/TOOL.map.
cd "$tree"
make ifdata.o ifne.o pee.o sponge.o mispipe.o lckdo.o parallel.o errno.o CFLAGS="$CFLAGS -Wall"
# shellcheck disable=SC2086 # bins is a list of words.
make $bins CFLAGS="$CFLAGS -Wall" LDFLAGS="-static -Wl,-Map=/work/maps/"
cd /
for b in $bins; do
    install -m 0755 "$tree/$b" "/work/stage/bin/$b"
done
stage_check
for b in $bins; do
    line=$("/work/stage/bin/$b" --version)
    [ "$line" = "$b (moreutils) $PKG_VERSION" ] || die "$b --version gives '$line'"
done
[ "$(printf 'a\nb\n' | /work/stage/bin/pee 'wc -l' cat | tr -d ' ' | sort | tr '\n' ' ')" = "2 a b " ] ||
    die "pee fails"
pack moreutils /work/stage
linked
finish
