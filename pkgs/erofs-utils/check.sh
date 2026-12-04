#!/bin/sh
# Check the assets of a build of erofs-utils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/erofs-utils/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds ./bin/mkfs.erofs,
# ./bin/fsck.erofs and ./bin/dump.erofs: static ELF files that report the
# version of pkg.toml.
#
# The --tar=f test: tartest.py writes a tar stream with numeric owners, a
# setuid file, a hard link, a symbolic link, a directory whose entry comes
# after its files, and the xattrs system.posix_acl_access,
# security.capability and user.*. mkfs.erofs --tar=f reads the stream on
# stdin as a user with no privileges (as root, the check runs it as the
# user 65534 with setpriv). Then the check proves each property:
# fsck.erofs checks the image; dump.erofs gives the owner, the links, the
# mode bits, the type and the time of each path; tartest.py reads the
# inode of each path from the image (the full mode with the setuid bit,
# the owner, each xattr and its value); fsck.erofs --extract, as the same
# user, writes the files with the setuid bit, the hard link and the
# symbolic link. The images with -zlz4hc, -zzstd, -zlzma and -zdeflate
# hold compressed data
# with the same bytes.
#
# Each program reports its version in an empty container (scratch) with
# no network; with no docker command, the check tells so and skips this
# step. Each file of the static link with a copyleft licence has its
# source asset in DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
work=$(mktemp -d)
image=static-pkgs-check-erofs-utils-$$
trap 'rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
die() { echo "check: $*" >&2; exit 1; }
progs="mkfs.erofs fsck.erofs dump.erofs"

a=$dist/erofs-utils-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$' | sort | tr '\n' ' ')
[ "$members" = "./bin/dump.erofs ./bin/fsck.erofs ./bin/mkfs.erofs " ] || die "$a holds $members"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
bin=$work/root/bin
for p in $progs; do
    sh "$CHECK_STATIC" "$bin/$p"
    line=$("$bin/$p" -V | sed -n 1p)
    [ "$line" = "$p (erofs-utils) $version" ] || die "$p reports '$line', not $p (erofs-utils) $version"
    echo "check: $line"
done
"$bin/fsck.erofs" -V | grep -q 'lz4.*zstd' || die "fsck.erofs has not the decompressors lz4 and zstd"
for z in lzma deflate; do
    "$bin/fsck.erofs" -V | grep -q "$z" || die "fsck.erofs has not the decompressor $z"
    "$bin/mkfs.erofs" --help 2>&1 | grep -q "$z" || die "mkfs.erofs has not the compressor $z"
done

# The test runs in $t as a user with no privileges.
t=$work/t
mkdir "$t"
if [ "$(id -u)" -eq 0 ]; then
    command -v setpriv > /dev/null 2>&1 || die "the check runs as root and has no setpriv"
    chmod 0755 "$work"
    chown 65534:65534 "$t"
    user() { setpriv --reuid=65534 --regid=65534 --clear-groups "$@"; }
else
    user() { "$@"; }
fi
user id
python3 -I "$here/tartest.py" tar > "$work/stream.tar"
python3 -I "$here/tartest.py" expect > "$work/expect.txt"
for z in none lz4hc zstd lzma deflate; do
    opt=
    [ "$z" = none ] || opt=-z$z
    # shellcheck disable=SC2086 # opt is empty or one word.
    user "$bin/mkfs.erofs" $opt --tar=f "$t/$z.img" /dev/stdin < "$work/stream.tar" > "$work/mkfs-$z.log" 2>&1 ||
        { cat "$work/mkfs-$z.log" >&2; die "mkfs.erofs $opt --tar=f fails with no privileges"; }
    "$bin/fsck.erofs" "$t/$z.img" || die "fsck.erofs fails on the image $z"
done
img=$t/none.img

# dump.erofs PATH IMAGE KIND UID GID LINKS ACCESS: check the inode of PATH
# and print its NID. Access shows the bits 0777 only.
dump() {
    TZ=UTC "$bin/dump.erofs" --path="$1" "$2" > "$work/dump.txt" || die "dump.erofs --path=$1 fails"
    # Path gives one name of the inode: of a hard link, maybe the other one.
    grep -q '^Path : /d' "$work/dump.txt" || die "dump.erofs gives no path for $1"
    grep -q "  $3\$" "$work/dump.txt" || die "$1 is not a $3: $(cat "$work/dump.txt")"
    grep -q "^Uid: $4   Gid: $5  Access: $7/" "$work/dump.txt" || die "$1 has not uid $4, gid $5, access $7"
    grep -q "Links: $6 " "$work/dump.txt" || die "$1 has not $6 links"
    sed -n 's/^NID: \([0-9]*\) .*/\1/p' "$work/dump.txt"
}
nid_dir=$(dump /d "$img" directory 42 43 2 0750)
nid_suid=$(dump /d/suid "$img" "regular file" 1234 5678 2 0755)
nid_hard=$(dump /d/hard "$img" "regular file" 1234 5678 2 0755)
nid_acl=$(dump /d/acl "$img" "regular file" 1234 5678 1 0640)
nid_sym=$(dump /d/sym "$img" "symlink file" 1234 5678 1 0777)
[ "$nid_suid" = "$nid_hard" ] || die "the hard link /d/hard is not the inode of /d/suid"
TZ=UTC "$bin/dump.erofs" --path=/d "$img" | grep -q '^Timestamp: 2023-11-14 22:13:20' ||
    die "/d has not the time of its late entry"
echo "check: dump.erofs: owners, links, types, mode bits and the late time of /d pass"

# tartest.py inode: the full mode, the owner and the xattrs of each inode.
for e in "/d $nid_dir" "/d/suid $nid_suid" "/d/hard $nid_hard" "/d/acl $nid_acl" "/d/sym $nid_sym"; do
    # shellcheck disable=SC2086 # e is two words.
    set -- $e
    python3 -I "$here/tartest.py" inode "$img" "$2" | sed "s|^|$1 |"
done | sort > "$work/got.txt"
sort "$work/expect.txt" | diff -u - "$work/got.txt" || die "the inodes of the image differ from the stream (above)"
for x in "/d/suid mode 104755" "/d/acl xattr system.posix_acl_access" "/d/suid xattr security.capability" \
    "/d/acl xattr user.test" "/d xattr user.late"; do
    grep -q "^$x" "$work/got.txt" || die "the image has no '$x'"
done
echo "check: the inodes keep the setuid mode, the owners and the xattrs (ACL, capability, user.*)"

# fsck.erofs --extract as the same user: the setuid bit, the hard link and
# the symbolic link. With no privileges, it writes no security.* xattr.
user "$bin/fsck.erofs" --extract="$t/x" --preserve-perms "$img" || die "fsck.erofs --extract fails"
[ "$(stat -c %a "$t/x/d/suid")" = 4755 ] || die "the extracted d/suid has the mode $(stat -c %a "$t/x/d/suid")"
[ "$(stat -c %a "$t/x/d")" = 750 ] || die "the extracted d has the mode $(stat -c %a "$t/x/d")"
[ "$(stat -c %Y "$t/x/d")" = 1700000000 ] || die "the extracted d has not the time of its late entry"
[ "$(stat -c '%h %i' "$t/x/d/suid")" = "$(stat -c '%h %i' "$t/x/d/hard")" ] || die "d/hard is not a hard link of d/suid"
[ "$(stat -c %h "$t/x/d/suid")" = 2 ] || die "d/suid has not 2 links"
[ "$(readlink "$t/x/d/sym")" = suid ] || die "d/sym is not the symbolic link to suid"
[ "$(cat "$t/x/d/acl")" = hello ] || die "d/acl has not the data of the stream"
for z in lz4hc zstd lzma deflate; do
    user "$bin/fsck.erofs" --extract="$t/x-$z" "$t/$z.img" || die "fsck.erofs --extract of the image $z fails"
    cmp "$t/x/d/suid" "$t/x-$z/d/suid" || die "d/suid of the image $z has other bytes"
    TZ=UTC "$bin/dump.erofs" --path=/d/suid "$t/$z.img" > "$work/dump.txt"
    sed -n 's/^Size: \([0-9]*\)  On-disk size: \([0-9]*\) .*/\1 \2/p' "$work/dump.txt" | {
        read -r size disk
        [ "$disk" -lt "$size" ] || die "d/suid of the image $z is not compressed ($disk of $size bytes)"
    }
done
echo "check: fsck.erofs --extract keeps the setuid bit, the hard link and the symbolic link; lz4hc, zstd, lzma and deflate pass"

if command -v docker > /dev/null 2>&1; then
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    for p in $progs; do
        line=$(docker run --rm --network none "$image" "/bin/$p" -V | sed -n 1p)
        [ "$line" = "$p (erofs-utils) $version" ] || die "$p in a scratch container reports '$line'"
        echo "check: $p in a scratch container: $line"
    done
else
    echo "check: no docker command: skip the test in a scratch container"
fi
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/erofs-utils-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: erofs-utils $release linux-$arch: the assets pass"
