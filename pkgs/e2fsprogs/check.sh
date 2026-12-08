#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of e2fsprogs on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/e2fsprogs/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of e2fsprogs in ./bin (static ELF files
# and links). mke2fs reports the version of pkg.toml. mkfs.ext4 makes a
# file system in a file, e2fsck finds no fault, tune2fs and e2label set a
# label, dumpe2fs reads it, debugfs writes a file, resize2fs grows it.
# fuse2fs reports its version and the version of libfuse 3; a mount
# needs /dev/fuse and the right to mount: the check runs no mount.
# mke2fs reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_static
b=$root/bin
for p in mke2fs mkfs.ext3 mkfs.ext4 e2fsck fsck.ext4 tune2fs e2label resize2fs debugfs dumpe2fs \
    chattr lsattr filefrag e2image badblocks fuse2fs; do
    [ -e "$b/$p" ] || die "no program $p"
done
ck_line "mke2fs $version " "$b/mke2fs" -V
ck_line "fuse2fs $version " "$b/fuse2fs" --version
"$b/fuse2fs" --version 2>&1 | grep -q '^FUSE library version 3\.' || die "fuse2fs gives no version of libfuse 3"
"$b/mkfs.ext4" -q -F "$work/img" 16M
"$b/e2fsck" -fn "$work/img" > /dev/null || die "e2fsck finds faults in a new file system"
"$b/e2label" "$work/img" tst
"$b/dumpe2fs" -h "$work/img" 2> /dev/null | grep -q 'volume name: *tst' || die "dumpe2fs does not read the label"
echo hi > "$work/f"
"$b/debugfs" -w -R "write $work/f f" "$work/img" > /dev/null 2>&1
[ "$("$b/debugfs" -R 'cat f' "$work/img" 2> /dev/null)" = hi ] || die "debugfs does not write a file"
"$b/resize2fs" "$work/img" 32M > /dev/null 2>&1 || die "resize2fs fails"
"$b/e2fsck" -fn "$work/img" > /dev/null || die "e2fsck finds faults after resize2fs"
echo "check: mkfs.ext4, e2fsck, e2label, dumpe2fs, debugfs and resize2fs run on a file"
ck_scratch "mke2fs $version " /bin/mke2fs -V
ck_end
