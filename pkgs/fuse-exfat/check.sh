#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of fuse-exfat on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/fuse-exfat/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of exfat in ./bin (static ELF files and
# links). Each program reports the version of pkg.toml. mkfs.exfat makes
# a file system in a file; exfatfsck finds no fault; exfatlabel sets and
# reads a label; dumpexfat reads it. A mount needs
# /dev/fuse and the right to mount: the check runs no mount.
# mount.exfat-fuse takes the order of mount(8) (SPEC DIR -o OPTIONS) and
# fails to open a missing file. mkexfatfs reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members fuse-exfat ./bin/mount.exfat-fuse ./bin/mount.exfat ./bin/mkexfatfs ./bin/mkfs.exfat \
    ./bin/exfatfsck ./bin/fsck.exfat ./bin/dumpexfat ./bin/exfatlabel ./bin/exfatattrib
ck_static
b=$root/bin
ck_line "FUSE exfat $version (libfuse2)" "$b/mount.exfat" -V
for p in mkexfatfs exfatfsck dumpexfat exfatlabel exfatattrib; do
    ck_line "$p $version" "$b/$p" -V
done
img=$work/img
truncate -s 64M "$img"
"$b/mkfs.exfat" -n TST "$img" > /dev/null
"$b/fsck.exfat" -n "$img" > /dev/null || die "exfatfsck finds faults in a new file system"
"$b/exfatlabel" "$img" NEW
[ "$("$b/exfatlabel" "$img")" = NEW ] || die "exfatlabel does not set the label"
"$b/dumpexfat" "$img" | grep -q '^Volume label *NEW$' || die "dumpexfat does not read the label"
"$b/fsck.exfat" -n "$img" > /dev/null || die "exfatfsck finds faults after exfatlabel"
echo "check: mkfs.exfat, exfatfsck, exfatlabel and dumpexfat run on a file"
mkdir "$work/mnt"
"$b/mount.exfat" "$work/no-such-file" "$work/mnt" -o ro > "$work/out.txt" 2>&1 || true
grep -q 'failed to open' "$work/out.txt" || die "mount.exfat SPEC DIR -o ro gives '$(cat "$work/out.txt")'"
echo "check: mount.exfat takes the order of mount(8) and fails to open a missing file"
ck_scratch "mkexfatfs $version" /bin/mkexfatfs -V
ck_end
