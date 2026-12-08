#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of gocryptfs on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/gocryptfs/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/gocryptfs and ./bin/gocryptfs-xray, static ELF
# files that report the version of pkg.toml. gocryptfs makes a new
# encrypted directory (-init), gocryptfs-xray decrypts its master key
# with the password, and gocryptfs -info reads its configuration. A mount
# needs /dev/fuse and the right to mount: the check runs no mount.
# gocryptfs reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members gocryptfs ./bin/gocryptfs ./bin/gocryptfs-xray
ck_static
b=$root/bin
ck_line "gocryptfs v$version without_openssl" "$b/gocryptfs" -version
ck_line "gocryptfs-xray v$version" "$b/gocryptfs-xray" -version
mkdir "$work/cipher"
"$b/gocryptfs" -q -init -scryptn 10 -extpass 'echo test-password' "$work/cipher" > /dev/null
"$b/gocryptfs" -info "$work/cipher" 2> /dev/null | grep -q '^FeatureFlags:' || die "gocryptfs -info reads no configuration"
echo test-password | "$b/gocryptfs-xray" -dumpmasterkey "$work/cipher/gocryptfs.conf" > "$work/key.txt" 2> /dev/null ||
    die "gocryptfs-xray does not decrypt the master key"
[ "$(tr -d ' \n' < "$work/key.txt" | wc -c)" -ge 64 ] || die "gocryptfs-xray gives no master key"
echo "check: gocryptfs -init and -info, gocryptfs-xray -dumpmasterkey"
ck_scratch "gocryptfs v$version" /bin/gocryptfs -version
ck_end
