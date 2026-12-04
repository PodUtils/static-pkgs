#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static util-linux in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of util-linux and its signature, and the
# source of zlib, ncurses and libcap-ng. /out/dist:
#   util-linux-RELEASE-linux-ARCH.tar.gz  ./bin/PROGRAM for each program
#   util-linux-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   util-linux-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start autoconf automake libtool bison flex bash
# The release of util-linux writes ChangeLog and the translations of po/
# again; the commit has older copies.
TREE_DIFF_OK='ChangeLog|po/.*'
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_ncurses
dep_libcap_ng

# tools/all_errnos of util-linux is a bash script (bash of Alpine).
# util-linux: each program but those of PAM (login, su, runuser, chfn,
# chsh), of systemd and of SELinux; ncurses (cfdisk, more, setterm, ul),
# zlib (fsck.cramfs, mkfs.cramfs), libcap-ng (setpriv); the libraries of
# util-linux are in each program. No NLS, no setuid at install (the
# owner of a host gives mount and umount the setuid bit). GNU ld writes
# the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --disable-nls --disable-rpath \
    --disable-login --disable-su --disable-runuser --disable-chfn-chsh --disable-liblastlog2 \
    --disable-pylibmount --disable-asciidoc --disable-poman --disable-makeinstall-chown \
    --disable-makeinstall-setuid --without-python --without-systemd --without-udev \
    --without-selinux --without-audit --without-econf --without-libmagic --without-readline \
    --without-cryptsetup --with-ncursesw --with-cap-ng \
    LIBS="$(pkgconf --static --libs ncursesw libcap-ng)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make DESTDIR=/work/dst install
cd /
find /work/dst -type f -perm -u+x | sort > /work/progs.txt
while read -r f; do
    [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
    case $f in */lib/*) continue ;; esac
    [ ! -e "/work/stage/bin/${f##*/}" ] || die "two programs ${f##*/}"
    cp "$f" /work/stage/bin/
done < /work/progs.txt
say "$(find /work/stage/bin -type f | wc -l) programs"
stage_check
b=/work/stage/bin
for p in mount umount lsblk findmnt fdisk sfdisk losetup nsenter unshare setpriv blkid wipefs \
    script hexdump lscpu more cfdisk setterm mkfs.cramfs uuidgen kill; do
    [ -x "$b/$p" ] || die "no program $p"
done
line=$($b/lsblk --version)
[ "$line" = "lsblk from util-linux $PKG_VERSION" ] || die "lsblk --version gives '$line'"
$b/setpriv --help | grep -q 'capabilities' || die "setpriv has no capabilities"
$b/uuidgen | grep -Eq '^[0-9a-f-]{36}$' || die "uuidgen fails"
pack "$PKG_NAME" /work/stage
linked dep:ncurses dep:zlib dep:libcap-ng
finish
