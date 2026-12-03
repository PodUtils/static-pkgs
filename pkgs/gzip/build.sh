#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU gzip in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkgscripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of gzip and its signature. /out/dist:
#   gzip-RELEASE-linux-ARCH.tar.gz      ./bin/gzip and the links gunzip
#                                       and zcat to gzip
#   gzip-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   gzip-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# gzip: static. With GNU_STANDARD=0, gzip decompresses when its name is
# gunzip, and writes to stdout when its name is zcat. The scripts zgrep, zdiff, zless, zmore,
# znew, zcmp, zforce and gzexe are not in the archive. GNU ld writes the
# map of the link to /work/maps/gzip.map.
# gzip.h defines the macro head, and gzip.c includes signal.h after
# gzip.h. On aarch64, bits/signal.h of musl has the member head (struct
# _aarch64_ctx head). So gzip.c includes signal.h before gzip.h.
# Reproduce: build gzip 1.15 in the Alpine image of linux/arm64; gzip.h:120
# stops with "expected ')' before '+' token".
cd "$tree"
sed -i 's|^#include "gzip.h"$|#include <signal.h>\n#include "gzip.h"|' gzip.c
grep -q '^#include <signal.h>$' gzip.c || die "gzip.c does not include signal.h before gzip.h"
./configure --prefix=/usr CPPFLAGS=-DGNU_STANDARD=0 LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/gzip" /work/stage/bin/gzip
ln -s gzip /work/stage/bin/gunzip
ln -s gzip /work/stage/bin/zcat
stage_check
b=/work/stage/bin
line=$($b/gzip --version | head -n1)
[ "$line" = "gzip $PKG_VERSION" ] || die "gzip --version gives '$line'"
head -c 1000000 /dev/urandom > /work/f
$b/gzip -9 -c /work/f | $b/zcat | cmp -s - /work/f || die "zcat does not give the input of gzip"
$b/gzip -c /work/f > /work/f.gz
$b/gunzip -c /work/f.gz | cmp -s - /work/f || die "gunzip does not give the input of gzip"
pack gzip /work/stage
linked
finish
