#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static Dropbear in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkgscripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of Dropbear and its signature, and the
# tarball of zlib. /out/dist:
#   dropbear-RELEASE-linux-ARCH.tar.gz  ./bin/dropbear, dbclient,
#                                       dropbearkey, dropbearconvert
#   dropbear-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   dropbear-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
dep_zlib

# Dropbear: each program apart, static, with zlib and no PAM. The paths:
# /etc/dropbear for the host keys, /usr/bin/dbclient for the client of
# dbclient -J. The scp of Dropbear is not in the archive: the package
# openssh has scp. GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --enable-static --with-zlib="$deps/zlib" --disable-pam \
    LDFLAGS="$LDFLAGS -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)" PROGRAMS="dropbear dbclient dropbearkey dropbearconvert" STATIC=1
cd /
for p in dropbear dbclient dropbearkey dropbearconvert; do
    cp "$tree/$p" /work/stage/bin/
done
stage_check
b=/work/stage/bin
line=$($b/dropbear -V 2>&1 | head -n1)
case $line in *"Dropbear v$PKG_VERSION"*) ;; *) die "dropbear -V gives '$line'" ;; esac
# A login of dbclient to dropbear on a local port with an ed25519 key.
# dropbear reads authorized_keys of the directory of -D; no directory
# above it can be writable by others.
mkdir -m 700 /work/db /work/db/ak
$b/dropbearkey -t ed25519 -f /work/db/host > /dev/null
$b/dropbearkey -t ed25519 -f /work/db/user > /dev/null
grep -q '^ssh-ed25519 ' /work/db/user.pub || die "dropbearkey makes no ed25519 key"
cp /work/db/user.pub /work/db/ak/authorized_keys
$b/dropbear -r /work/db/host -p 127.0.0.1:22998 -P /work/db/pid -D /work/db/ak -s -E 2> /work/db/log
n=0
until [ -s /work/db/pid ] || [ "$n" -ge 50 ]; do n=$((n + 1)); sleep 0.1; done
got=$($b/dbclient -y -y -i /work/db/user -p 22998 root@127.0.0.1 echo ok 2> /work/db/err) || true
kill "$(cat /work/db/pid)" || true
[ "$got" = ok ] || { cat /work/db/err /work/db/log >&2; die "dbclient does not log in to dropbear"; }
say "dbclient logs in to dropbear with an ed25519 key"
pack dropbear /work/stage
linked dep:zlib
finish
