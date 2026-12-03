#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of exfatprogs on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/exfatprogs/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of exfatprogs in ./bin, static ELF files
# that report the version of pkg.toml. mkfs.exfat makes a file system in
# a file; fsck.exfat finds no fault; exfatlabel sets and reads a label;
# tune.exfat sets the serial; dump.exfat reads the file system;
# exfat2img writes an image of it, and fsck.exfat checks that image.
# lsdosattr lists the attributes of a directory of the host (vfat or
# exfat only: it gives an error on another file system). mkfs.exfat
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="mkfs.exfat fsck.exfat tune.exfat exfatlabel dump.exfat exfat2img lsdosattr chdosattr"
# shellcheck disable=SC2046 # one word for each program.
ck_members exfatprogs $(for p in $progs; do echo "./bin/$p"; done)
ck_static
b=$root/bin
for p in $progs; do
    ck_line "exfatprogs version : $version " "$b/$p" -V
done
img=$work/img
truncate -s 64M "$img"
"$b/mkfs.exfat" -L TST "$img" > /dev/null
"$b/fsck.exfat" -n "$img" > /dev/null || die "fsck.exfat finds faults in a new file system"
"$b/exfatlabel" "$img" NEW > /dev/null
"$b/exfatlabel" "$img" | grep -q NEW || die "exfatlabel does not set the label"
"$b/tune.exfat" -I 0x12345678 "$img" > /dev/null
"$b/tune.exfat" -i "$img" | grep -qi '0x12345678' || die "tune.exfat does not set the serial"
"$b/dump.exfat" "$img" > "$work/dump.txt" 2>&1 || die "dump.exfat fails"
grep -qi 'volume' "$work/dump.txt" || die "dump.exfat gives no volume"
"$b/exfat2img" -o "$work/img2" "$img" > /dev/null 2>&1 || die "exfat2img fails"
"$b/fsck.exfat" -n "$work/img2" > /dev/null || die "fsck.exfat finds faults in the image of exfat2img"
"$b/fsck.exfat" -n "$img" > /dev/null || die "fsck.exfat finds faults after the changes"
echo "check: mkfs.exfat, fsck.exfat, exfatlabel, tune.exfat, dump.exfat and exfat2img run on a file"
ck_scratch "exfatprogs version : $version " /bin/mkfs.exfat -V
ck_end
