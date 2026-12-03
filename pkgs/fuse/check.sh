#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of fuse on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/fuse/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/fusermount, ./bin/mount.fuse and
# ./bin/ulockmgr_server, static ELF files that report the version of
# pkg.toml. A mount needs /dev/fuse and the right to mount: the check runs
# no mount. fusermount refuses to unmount a directory that is not a mount
# of FUSE, and mount.fuse gives its usage. fusermount reports its version
# in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members fuse ./bin/fusermount ./bin/mount.fuse ./bin/ulockmgr_server
ck_static
b=$root/bin
for p in fusermount mount.fuse ulockmgr_server; do
    ck_line "$p version: $version" "$b/$p" -V
done
mkdir "$work/mnt"
# As root: a user with no setuid bit gets EPERM before the check of mtab.
if ck_root "$b/fusermount" -u "$work/mnt" > "$work/out.txt" 2>&1; then
    die "fusermount -u unmounts a directory that is not a mount"
fi
grep -q 'not found in /etc/mtab\|not mounted\|Invalid argument\|entry for' "$work/out.txt" ||
    die "fusermount -u gives '$(cat "$work/out.txt")'"
ck_line "usage: " "$b/mount.fuse"
echo "check: fusermount refuses a directory that is not a mount; mount.fuse gives its usage"
ck_scratch "fusermount version: $version" /bin/fusermount -V
ck_end
