#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of gzip on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/gzip/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/gzip (a static ELF) and the links gunzip and
# zcat. Each name reports the version of pkg.toml; gzip, gunzip and zcat
# round-trip 3 MB, and gzip -t tests the file. gzip reports its version
# in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members gzip ./bin/gzip ./bin/gunzip ./bin/zcat
ck_static
b=$root/bin
for p in gzip gunzip zcat; do
    ck_line "$p $version" "$b/$p" --version
done
head -c 3000000 /dev/urandom > "$work/f"
"$b/gzip" -c "$work/f" > "$work/f.gz"
"$b/gzip" -t "$work/f.gz" || die "gzip -t fails"
"$b/gunzip" -c "$work/f.gz" | cmp -s - "$work/f" || die "gunzip does not give the input of gzip"
"$b/zcat" "$work/f.gz" | cmp -s - "$work/f" || die "zcat does not give the input of gzip"
echo "check: gzip, gunzip and zcat round-trip 3 MB"
ck_scratch "gzip $version" /bin/gzip --version
ck_end
