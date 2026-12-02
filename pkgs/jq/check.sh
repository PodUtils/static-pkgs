#!/bin/sh
# Check the assets of a build of jq on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/jq/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/jq, a static ELF that reports the version of pkg.toml. jq runs a
# filter, a regular expression (Oniguruma) and a decimal number. jq
# reports its version in an empty container (scratch) with no network;
# with no docker command, the check tells so and skips this step. Each
# file of the static link with a copyleft licence has its source asset
# in DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
work=$(mktemp -d)
image=static-pkgs-check-jq-$$
trap 'rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/jq-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/jq" ] || die "$a holds $members, not ./bin/jq"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
jq=$work/root/bin/jq
sh "$CHECK_STATIC" "$jq"
line=$("$jq" --version)
[ "$line" = "jq-$version" ] || die "jq reports '$line', not jq-$version"
echo "check: jq: $line"

out=$(echo '{"a":[1,2,3],"b":"x-yy-z"}' | "$jq" -c '{s: (.a | map(. * 2) | add), m: [.b | scan("y+")]}')
[ "$out" = '{"s":12,"m":["yy"]}' ] || die "jq gives '$out' for a filter"
out=$(echo '100000000000000000001' | "$jq" -c '.')
[ "$out" = 100000000000000000001 ] || die "jq changes a large number to '$out'"
echo "check: jq runs a filter, a regular expression and a large number"

if command -v docker > /dev/null 2>&1; then
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/jq --version)
    [ "$line" = "jq-$version" ] || die "jq in a scratch container reports '$line'"
    echo "check: jq in a scratch container: $line"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/jq-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: jq $release linux-$arch: the assets pass"
