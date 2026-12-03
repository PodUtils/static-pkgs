#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of zstd on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/zstd/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/zstd (a static ELF) and the links zstdmt,
# unzstd, zstdcat. zstd reports the version of pkg.toml and compresses
# and decompresses the formats zstd, gzip, xz, lzma and lz4 with threads.
# It reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members zstd ./bin/zstd ./bin/zstdmt ./bin/unzstd ./bin/zstdcat
ck_static
b=$root/bin
ck_line " v$version," "$b/zstd" -V
ck_line " v$version," "$b/zstdmt" -V
head -c 3000000 /dev/urandom > "$work/f"
for fmt in zstd gzip xz lzma lz4; do
    "$b/zstd" -q -T0 -c --format="$fmt" "$work/f" | "$b/zstdcat" | cmp -s - "$work/f" ||
        die "zstd does not round-trip the format $fmt"
done
"$b/zstd" -q -c "$work/f" | "$b/unzstd" -c | cmp -s - "$work/f" || die "unzstd does not give the input"
echo "check: zstd round-trips 3 MB in the formats zstd, gzip, xz, lzma and lz4"
ck_scratch " v$version," /bin/zstd -V
ck_end
