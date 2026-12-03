#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU findutils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of findutils and of each [[dep]]. /out/dist:
#   findutils-RELEASE-linux-ARCH.tar.gz  ./bin/find, ./bin/xargs, ./bin/locate, ./bin/frcode, ./bin/updatedb
#   findutils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   findutils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# findutils: find, xargs and the programs of locate (locate and frcode
# are ELF files; updatedb is a sh script that runs find and frcode of
# /usr/bin and /usr/libexec). No NLS, no SELinux. The configure of
# findutils refuses root (FORCE_UNSAFE_CONFIGURE). GNU ld writes the map
# of each link to /work/maps/PROGRAM.map.
cd "$tree"
FORCE_UNSAFE_CONFIGURE=1 ./configure --prefix=/usr --libexecdir=/usr/bin --localstatedir=/var/lib/locate \
    --disable-nls --without-selinux LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/find/find" /work/stage/bin/find
cp "$tree/xargs/xargs" /work/stage/bin/xargs
cp "$tree/locate/locate" /work/stage/bin/locate
cp "$tree/locate/frcode" /work/stage/bin/frcode
cp "$tree/locate/updatedb" /work/stage/bin/updatedb
stage_check
b=/work/stage/bin
for p in find xargs locate; do
    line=$($b/$p --version | head -n1)
    [ "$line" = "$p (GNU findutils) $PKG_VERSION" ] || die "$p --version gives '$line'"
done
mkdir -p /work/t/a/b
touch /work/t/a/b/f
[ "$($b/find /work/t -name f -type f)" = /work/t/a/b/f ] || die "find does not find a file"
pack findutils /work/stage
linked
finish
