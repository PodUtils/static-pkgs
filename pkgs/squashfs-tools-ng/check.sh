#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of squashfs-tools-ng on the host that built
# them.
#
#   CHECK_STATIC=PATH sh pkgs/squashfs-tools-ng/check.sh DIST RELEASE ARCH
#
# The archive holds the five programs in ./bin, static ELF files that
# report the version of pkg.toml. gensquashfs packs a directory with each
# compressor and rdsquashfs unpacks it; sqfsdiff finds no difference
# between two images of the same tree; sqfs2tar writes a tar of an image
# (with xz and bzip2), and tar2sqfs packs the tar again; tar2sqfs stops
# with an error on a truncated bzip2 stream. gensquashfs
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="gensquashfs rdsquashfs sqfs2tar tar2sqfs sqfsdiff"
# shellcheck disable=SC2046 # one word for each program.
ck_members squashfs-tools-ng $(for p in $progs; do echo "./bin/$p"; done)
ck_static
b=$root/bin
for p in $progs; do
    ck_line "$p (squashfs-tools-ng) $version" "$b/$p" --version
done
t=$work/t
mkdir -p "$t/d/e"
head -c 300000 /dev/urandom > "$t/d/f"
echo hello > "$t/d/e/g"
ln -s f "$t/d/l"
for z in gzip lzma lzo lz4 xz zstd; do
    rm -rf "$work/x"
    "$b/gensquashfs" -q -c "$z" -D "$t" "$work/$z.sqfs"
    "$b/rdsquashfs" -q -u / -p "$work/x" "$work/$z.sqfs"
    cmp -s "$work/x/d/f" "$t/d/f" || die "gensquashfs -c $z does not round-trip"
    [ "$(readlink "$work/x/d/l")" = f ] || die "gensquashfs -c $z loses a link"
done
"$b/sqfsdiff" -a "$work/gzip.sqfs" -b "$work/zstd.sqfs" || die "sqfsdiff finds a difference in the same tree"
for z in xz bzip2; do
    "$b/sqfs2tar" --compressor "$z" "$work/xz.sqfs" > "$work/a.tar.$z"
    "$b/tar2sqfs" -q -c lz4 "$work/t-$z.sqfs" < "$work/a.tar.$z"
    "$b/sqfsdiff" -a "$work/xz.sqfs" -b "$work/t-$z.sqfs" > /dev/null ||
        die "sqfs2tar and tar2sqfs (tar with $z) do not round-trip"
done
head -c 1000 "$work/a.tar.bzip2" > "$work/cut.tar.bz2"
if timeout 60 "$b/tar2sqfs" -q "$work/cut.sqfs" < "$work/cut.tar.bz2" 2> /dev/null; then
    die "tar2sqfs takes a truncated bzip2 stream"
fi
echo "check: gensquashfs and rdsquashfs round-trip with each compressor; sqfsdiff, sqfs2tar and tar2sqfs pass"
ck_scratch "gensquashfs (squashfs-tools-ng) $version" /bin/gensquashfs --version
ck_end
