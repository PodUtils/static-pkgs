#!/bin/sh
# The check of the mirror package dwarfs (scripts/mirror-check.sh), and a
# functional test: mkdwarfs makes an image of a small tree, dwarfsck
# checks the image, and dwarfsextract gives back the same tree. The FUSE
# mount of dwarfs needs /dev/fuse: the check does not mount.
#
#   CHECK_STATIC=PATH sh pkgs/dwarfs/check.sh DIST RELEASE ARCH
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
sh "$here/../../scripts/mirror-check.sh" "$here" "$@"
die() { echo "check: $*" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$1/dwarfs-$2-linux-$3.tar.gz" -C "$work"
b=$work/bin
mkdir -p "$work/in/sub" "$work/out"
printf 'hello dwarfs\n' > "$work/in/a.txt"
printf 'hello dwarfs\n' > "$work/in/sub/b.txt"
seq 1 5000 > "$work/in/sub/n.txt"
ln -s a.txt "$work/in/link"
"$b/mkdwarfs" -i "$work/in" -o "$work/img.dwarfs" -l 3 --log-level=error --no-progress || die "mkdwarfs fails"
"$b/dwarfsck" -i "$work/img.dwarfs" --check-integrity > /dev/null 2>&1 || die "dwarfsck fails"
"$b/dwarfsck" -i "$work/img.dwarfs" -l 2> /dev/null | grep -q 'sub/n.txt' || die "dwarfsck -l does not list sub/n.txt"
"$b/dwarfsextract" -i "$work/img.dwarfs" -o "$work/out" --log-level=error || die "dwarfsextract fails"
diff -r --no-dereference "$work/in" "$work/out" || die "the tree of dwarfsextract is not the input tree"
echo "check: mkdwarfs, dwarfsck and dwarfsextract give back the same tree"
