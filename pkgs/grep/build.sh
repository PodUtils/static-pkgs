#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU grep in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of grep and of each [[dep]]. /out/dist:
#   grep-RELEASE-linux-ARCH.tar.gz  ./bin/grep
#   grep-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   grep-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_pcre2

# grep: PCRE2 for -P; no NLS. The scripts egrep and fgrep are not in the
# archive (grep -E and grep -F). GNU ld writes the map of the link to
# /work/maps/grep.map.
cd "$tree"
./configure --prefix=/usr --enable-perl-regexp --disable-nls \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
grep -q '#define HAVE_LIBPCRE 1' config.h || die "grep has no PCRE2"
make -j"$(nproc)"
cd /
cp "$tree/src/grep" /work/stage/bin/grep
stage_check
b=/work/stage/bin
line=$($b/grep --version | head -n1)
[ "$line" = "grep (GNU grep) $PKG_VERSION" ] || die "grep --version gives '$line'"
printf 'a1\nb22\nc333\n' > /work/f
[ "$($b/grep -cP '\d{2,}' /work/f)" = 2 ] || die "grep -P does not match"
[ "$($b/grep -cE '^(a|c)' /work/f)" = 2 ] || die "grep -E does not match"
pack grep /work/stage
linked dep:pcre2
finish
