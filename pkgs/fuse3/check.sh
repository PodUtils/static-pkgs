#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of fuse3 on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/fuse3/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/fusermount3 and ./bin/mount.fuse3, static ELF
# files that report the version of pkg.toml. A mount needs /dev/fuse and
# the right to mount: the check runs no mount. fusermount3 refuses to
# unmount a directory that is not a mount of FUSE, and mount.fuse3 gives
# its usage. fusermount3 reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members fuse3 ./bin/fusermount3 ./bin/mount.fuse3
ck_static
b=$root/bin
ck_line "fusermount3 version: $version" "$b/fusermount3" -V
ck_line "mount.fuse3 version: $version" "$b/mount.fuse3" -V
mkdir "$work/mnt"
# As root: a user with no setuid bit gets EPERM before the check of mtab.
if ck_root "$b/fusermount3" -u "$work/mnt" > "$work/out.txt" 2>&1; then
    die "fusermount3 -u unmounts a directory that is not a mount"
fi
grep -q 'not found in /etc/mtab\|not mounted\|Invalid argument\|entry for' "$work/out.txt" ||
    die "fusermount3 -u gives '$(cat "$work/out.txt")'"
ck_line "usage: " "$b/mount.fuse3"
echo "check: fusermount3 refuses a directory that is not a mount; mount.fuse3 gives its usage"
ck_scratch "fusermount3 version: $version" /bin/fusermount3 -V
ck_end
