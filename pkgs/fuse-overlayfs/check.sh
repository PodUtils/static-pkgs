#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of fuse-overlayfs on the host that built
# them.
#
#   CHECK_STATIC=PATH sh pkgs/fuse-overlayfs/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/fuse-overlayfs, a static ELF file that reports
# the version of pkg.toml and the version of libfuse of pkg.toml. A mount
# needs /dev/fuse and the right to mount: the check runs no mount.
# fuse-overlayfs refuses the option redirect_dir=on. It reports its version
# in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members fuse-overlayfs ./bin/fuse-overlayfs
ck_static
b=$root/bin
ck_line "fuse-overlayfs: version $version" "$b/fuse-overlayfs" --version
"$b/fuse-overlayfs" --version 2> /dev/null | grep -q '^FUSE library version 3\.' || die "fuse-overlayfs gives no version of libfuse 3"
mkdir "$work/mnt"
if "$b/fuse-overlayfs" -o "lowerdir=$work,redirect_dir=on" "$work/mnt" > "$work/out.txt" 2>&1; then
    die "fuse-overlayfs mounts with redirect_dir=on"
fi
grep -q 'only supports redirect_dir=off' "$work/out.txt" ||
    die "fuse-overlayfs with redirect_dir=on gives '$(cat "$work/out.txt")'"
echo "check: fuse-overlayfs parses its options and refuses redirect_dir=on"
ck_scratch "fuse-overlayfs: version $version" /bin/fuse-overlayfs --version
ck_end
