#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of rsync on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/rsync/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/rsync, a static ELF that reports the version of
# pkg.toml and its features. rsync copies a tree with each checksum and
# compression, and in a second run copies no file. rsync reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members rsync ./bin/rsync
ck_static
b=$root/bin
ck_line "rsync  version $version " "$b/rsync" --version
for f in xxh128 zstd lz4 ACLs xattrs openssl-crypto; do
    "$b/rsync" --version | grep -q -- "$f" || die "rsync has no $f"
done
mkdir -p "$work/a/d"
head -c 200000 /dev/urandom > "$work/a/d/f"
echo x > "$work/a/g"
for c in xxh128 md5 md4; do
    for z in zstd lz4 zlib; do
        rm -rf "$work/b"
        "$b/rsync" -a --checksum-choice=$c --compress-choice=$z -z "$work/a/" "$work/b/"
        cmp -s "$work/a/d/f" "$work/b/d/f" || die "rsync $c $z does not copy a file"
    done
done
[ -z "$("$b/rsync" -a -i "$work/a/" "$work/b/")" ] || die "rsync copies again"
echo "check: rsync copies a tree with xxh128, md5, md4 and zstd, lz4, zlib"
ck_scratch "rsync  version $version " /bin/rsync --version
ck_end
