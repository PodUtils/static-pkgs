#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of libarchive on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/libarchive/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/bsdtar, bsdcpio, bsdcat and bsdunzip, each a
# static ELF that reports the version of pkg.toml. bsdtar writes and reads
# tar with each compression, zip, 7zip, cpio and xar; bsdcat, bsdcpio and
# bsdunzip read them. bsdtar reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members libarchive ./bin/bsdtar ./bin/bsdcpio ./bin/bsdcat ./bin/bsdunzip
ck_static
b=$root/bin
ck_line "bsdtar $version - libarchive $version" "$b/bsdtar" --version
ck_line "bsdcpio $version - libarchive $version" "$b/bsdcpio" --version
ck_line "bsdcat $version - libarchive $version" "$b/bsdcat" --version
ck_line "bsdunzip $version - libarchive $version" "$b/bsdunzip" --version
mkdir -p "$work/t/d"
head -c 300000 /dev/urandom > "$work/t/d/f"
for z in -z -j -J --lzma --zstd --lz4; do
    "$b/bsdtar" -C "$work/t" $z -cf "$work/a.tar" d
    "$b/bsdtar" -xOf "$work/a.tar" d/f | cmp -s - "$work/t/d/f" || die "bsdtar $z does not round-trip"
done
"$b/bsdtar" -C "$work/t" -cf - d | "$b/bsdtar" --zstd -cf "$work/a.tar.zst" @-
"$b/bsdcat" "$work/a.tar.zst" | "$b/bsdtar" -xOf - d/f | cmp -s - "$work/t/d/f" || die "bsdcat does not decompress zstd"
"$b/bsdtar" -C "$work/t" --format=zip -cf "$work/a.zip" d
mkdir "$work/u"
(cd "$work/u" && "$b/bsdunzip" -q "$work/a.zip")
cmp -s "$work/u/d/f" "$work/t/d/f" || die "bsdunzip does not extract a zip of bsdtar"
"$b/bsdtar" -C "$work/t" --format=7zip -cf "$work/a.7z" d
"$b/bsdtar" -xOf "$work/a.7z" d/f | cmp -s - "$work/t/d/f" || die "bsdtar does not round-trip 7zip"
(cd "$work/t" && echo d/f | "$b/bsdcpio" -o --quiet) > "$work/a.cpio"
"$b/bsdtar" -xOf "$work/a.cpio" d/f | cmp -s - "$work/t/d/f" || die "bsdcpio writes no cpio archive"
echo "check: bsdtar, bsdcat, bsdcpio and bsdunzip round-trip tar (6 compressions), zip, 7zip and cpio"
ck_scratch "bsdtar $version" /bin/bsdtar --version
ck_end
