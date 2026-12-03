#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static dateutils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of dateutils and of each [[dep]]. /out/dist:
#   dateutils-RELEASE-linux-ARCH.tar.gz  ./bin/dateadd, ./bin/dateconv, ./bin/datediff, ./bin/dategrep, ./bin/dateround, ./bin/dateseq, ./bin/datesort, ./bin/datetest, ./bin/datezone, ./bin/strptime, ./bin/dadd, ./bin/dconv, ./bin/ddiff, ./bin/dgrep, ./bin/dround, ./bin/dseq, ./bin/dsort, ./bin/dtest, ./bin/dzone
#   dateutils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   dateutils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source

# dateutils: each tool, leap seconds, the names date* of a normal install
# and the short links d*, no tzmap download. The build names the tools
# dadd, dconv, ...: copy the map of each link to the installed name.
# libtool links with -all-static; GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-tzmap-fetch || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
for p in add conv diff grep round seq sort test zone; do
    cp "/work/maps/d$p.map" "/work/maps/date$p.map"
done
cd /
cp "$tree/src/dadd" /work/stage/bin/dateadd
cp "$tree/src/dconv" /work/stage/bin/dateconv
cp "$tree/src/ddiff" /work/stage/bin/datediff
cp "$tree/src/dgrep" /work/stage/bin/dategrep
cp "$tree/src/dround" /work/stage/bin/dateround
cp "$tree/src/dseq" /work/stage/bin/dateseq
cp "$tree/src/dsort" /work/stage/bin/datesort
cp "$tree/src/dtest" /work/stage/bin/datetest
cp "$tree/src/dzone" /work/stage/bin/datezone
cp "$tree/src/strptime" /work/stage/bin/strptime
ln -s dateadd /work/stage/bin/dadd
ln -s dateconv /work/stage/bin/dconv
ln -s datediff /work/stage/bin/ddiff
ln -s dategrep /work/stage/bin/dgrep
ln -s dateround /work/stage/bin/dround
ln -s dateseq /work/stage/bin/dseq
ln -s datesort /work/stage/bin/dsort
ln -s datetest /work/stage/bin/dtest
ln -s datezone /work/stage/bin/dzone
stage_check
b=/work/stage/bin
line=$($b/dateadd --version | head -n1)
case $line in *"$PKG_VERSION"*) ;; *) die "dateadd --version gives '$line'" ;; esac
[ "$($b/dateadd 2026-01-31 +1d)" = 2026-02-01 ] || die "dateadd fails"
pack dateutils /work/stage
linked
finish
