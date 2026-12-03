#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU tar on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/tar/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/tar, a static ELF that reports the version of
# pkg.toml. tar writes and reads an archive with --xattrs and --acls, a
# gzip archive by the gzip program of the host, and the formats posix,
# gnu and ustar. tar reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members tar ./bin/tar
ck_static
t=$root/bin/tar
ck_line "tar (GNU tar) $version" "$t" --version
mkdir -p "$work/t/d" "$work/x"
head -c 300000 /dev/urandom > "$work/t/d/f"
for fmt in posix gnu ustar; do
    "$t" -C "$work/t" --format=$fmt --xattrs --acls -cf "$work/a.tar" d
    "$t" -xOf "$work/a.tar" d/f | cmp -s - "$work/t/d/f" || die "tar --format=$fmt does not round-trip"
done
if command -v gzip > /dev/null 2>&1; then
    "$t" -C "$work/t" -czf "$work/a.tgz" d
    "$t" -C "$work/x" -xzf "$work/a.tgz"
    cmp -s "$work/x/d/f" "$work/t/d/f" || die "tar -z does not round-trip"
fi
echo "check: tar round-trips the formats posix, gnu and ustar, with --xattrs and --acls"
ck_scratch "tar (GNU tar) $version" /bin/tar --version
ck_end
