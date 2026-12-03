#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of Dropbear on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/dropbear/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/dropbear, dbclient, dropbearkey and
# dropbearconvert, each a static ELF that reports the version of
# pkg.toml. dropbearkey makes keys; dropbearconvert converts a key. A
# login of dbclient to dropbear needs an authorized_keys file with no
# directory above it writable by others: build.sh runs it in its
# container. dropbear reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members dropbear ./bin/dropbear ./bin/dbclient ./bin/dropbearkey ./bin/dropbearconvert
ck_static
b=$root/bin
ck_line "Dropbear v$version" "$b/dropbear" -V
ck_line "Dropbear v$version" "$b/dbclient" -V
"$b/dropbearkey" -t ed25519 -f "$work/host" > /dev/null
"$b/dropbearkey" -t ed25519 -f "$work/user" > /dev/null
grep -q '^ssh-ed25519 ' "$work/user.pub" || die "dropbearkey writes no public key"
"$b/dropbearconvert" dropbear openssh "$work/user" "$work/user.openssh" > /dev/null 2>&1 ||
    die "dropbearconvert does not convert a key"
grep -q 'BEGIN OPENSSH PRIVATE KEY' "$work/user.openssh" || die "dropbearconvert writes no OpenSSH key"
echo "check: dropbearkey makes keys; dropbearconvert converts a key"
ck_scratch "Dropbear v$version" /bin/dropbear -V
ck_end
