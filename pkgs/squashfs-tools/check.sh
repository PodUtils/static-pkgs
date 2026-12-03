#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of squashfs-tools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/squashfs-tools/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/mksquashfs and unsquashfs, each a static ELF, and
# the links sqfstar and sqfscat. Each program reports the version of
# pkg.toml. mksquashfs makes an image with each compressor, unsquashfs
# unpacks it with the same files, sqfstar makes an image from a tar
# archive and sqfscat prints a file of it. mksquashfs reports its version
# in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members squashfs-tools ./bin/mksquashfs ./bin/unsquashfs ./bin/sqfstar ./bin/sqfscat
ck_static
b=$root/bin
ck_line "mksquashfs version $version " "$b/mksquashfs" -version
ck_line "unsquashfs version $version " "$b/unsquashfs" -version
ck_line "sqfstar version $version " "$b/sqfstar" -version
ck_line "sqfscat version $version " "$b/sqfscat" -version
mkdir -p "$work/in/d"
echo static-pkgs > "$work/in/d/f"
seq 1 5000 > "$work/in/n"
for c in gzip xz lzo lz4 zstd; do
    "$b/mksquashfs" "$work/in" "$work/$c.sqfs" -comp "$c" -noappend -quiet > /dev/null || die "mksquashfs -comp $c fails"
    "$b/unsquashfs" -q -d "$work/out-$c" "$work/$c.sqfs" > /dev/null || die "unsquashfs of $c fails"
    diff -r "$work/in" "$work/out-$c" || die "the files of the $c image differ"
done
(cd "$work/in" && tar -cf - .) | "$b/sqfstar" -quiet "$work/t.sqfs" > /dev/null || die "sqfstar fails"
[ "$("$b/sqfscat" "$work/t.sqfs" d/f)" = static-pkgs ] || die "sqfscat fails"
echo "check: mksquashfs and unsquashfs with gzip, xz, lzo, lz4 and zstd; sqfstar and sqfscat run"
ck_scratch "mksquashfs version $version " /bin/mksquashfs -version
ck_end
