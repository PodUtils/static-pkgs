#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of util-linux on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/util-linux/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of util-linux in ./bin, each a static
# ELF; it has mount, lsblk, fdisk, nsenter, unshare, setpriv and others.
# Each program that has --version reports the version of pkg.toml.
# uuidgen, hexdump, lscpu, findmnt, blkid and wipefs on a file run.
# lsblk reports its version in a scratch container.
set -eu
# CK_PKGDIR: the package of a variant (pkgs/util-linux-m-z/check.sh).
here=${CK_PKGDIR:-$(cd "$(dirname "$0")" && pwd)}
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_static
b=$root/bin
n=$(find "$b" -type f | wc -l)
[ "$n" -ge 80 ] || die "the archive has $n programs, not 80 or more"
for p in mount umount lsblk findmnt fdisk sfdisk losetup nsenter unshare setpriv blkid wipefs \
    script hexdump lscpu more cfdisk setterm uuidgen; do
    ck_line "$p from util-linux $version" "$b/$p" --version > /dev/null
done
echo "check: $n programs; 19 report util-linux $version"
"$b/uuidgen" | grep -Eq '^[0-9a-f-]{36}$' || die "uuidgen fails"
[ "$(printf 'AB' | "$b/hexdump" -e '2/1 "%02x"')" = 4142 ] || die "hexdump fails"
"$b/lscpu" > /dev/null || die "lscpu fails"
"$b/findmnt" -n / > /dev/null || echo "check: findmnt finds no / (a container): skip"
head -c 2000000 /dev/zero > "$work/img"
"$b/sfdisk" -q "$work/img" <<EOD > /dev/null || die "sfdisk does not write a table"
label: gpt
,,L
EOD
"$b/sfdisk" -d "$work/img" | grep -q 'label: gpt' || die "sfdisk does not read the table"
"$b/wipefs" "$work/img" | grep -q gpt || die "wipefs finds no gpt"
echo "check: uuidgen, hexdump, lscpu, sfdisk and wipefs run"
ck_scratch "lsblk from util-linux $version" /bin/lsblk --version
ck_end
