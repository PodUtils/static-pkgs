#!/bin/sh
# Check the assets of a build of node on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/node/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/node, a static ELF that reports the version of pkg.toml. A
# foreign host runs node with qemu-user (the CPU of cross_cpu). node runs
# features.mjs with no flag: SIMD, memory64 and JSPI of WebAssembly pass
# (but the features of the host in features-absent.txt, which must fail),
# and the output is the features asset of the build. Each file of the
# static link with a copyleft licence has its source asset in
# DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
# The CPU of qemu-user for a foreign host, as in the build (cross.sh).
# shellcheck source=pkgs/node/cross.sh
. "$here/cross.sh"
QEMU_CPU=$(cross_cpu "$arch")
if [ -n "$QEMU_CPU" ]; then export QEMU_CPU; else unset QEMU_CPU; fi
# The options of node of the caller do not apply: a 32-bit node stops
# with "Fatal JavaScript out of memory" at --max-old-space-size=8192.
unset NODE_OPTIONS
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/node-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/node" ] || die "$a holds $members, not ./bin/node"
tar -xzf "$a" -C "$work"
sh "$CHECK_STATIC" "$work/bin/node"
line=$("$work/bin/node" --version)
[ "$line" = "v$version" ] || die "node reports '$line', not v$version"
echo "check: node: $line"

features=$dist/node-$release-linux-$arch.features.txt
[ -f "$features" ] || die "no asset $features"
absent=$(awk -v a="$arch" '$1 == a { print $2 }' "$here/features-absent.txt")
# shellcheck disable=SC2086 # absent is a list of words.
"$work/bin/node" "$here/features.mjs" $absent > "$work/features.txt" || {
    cat "$work/features.txt" >&2
    die "node fails a feature of WebAssembly"
}
cat "$work/features.txt"
cmp -s "$work/features.txt" "$features" || die "$features is not the output of features.mjs"
"$work/bin/node" -e 'require("node:crypto").createHash("sha256").update("x").digest("hex"); new Intl.DateTimeFormat("de").format(0)' ||
    die "node fails crypto or Intl"
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/node-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: node $release linux-$arch: the assets pass"
