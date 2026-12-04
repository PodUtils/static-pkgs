#!/bin/sh
# Check the assets of a build of busybox on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/busybox/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/busybox, a static ELF that reports the version of pkg.toml.
# busybox runs its shell and some applets, and has the applet tc. busybox reports its version and
# runs its shell in an empty container (scratch) with no network; with no
# docker command, the check tells so and skips this step. Each file of the
# static link with a copyleft licence has its source asset in
# DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
version_re=$(echo "$version" | sed 's/\./\\./g')
work=$(mktemp -d)
image=static-pkgs-check-busybox-$$
trap 'rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/busybox-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/busybox" ] || die "$a holds $members, not ./bin/busybox"
[ -f "$dist/busybox-$release-linux-$arch.config" ] || die "no asset busybox-$release-linux-$arch.config"
for o in CONFIG_STATIC=y CONFIG_TC=y CONFIG_FEATURE_TC_INGRESS=y; do
    grep -qx "$o" "$dist/busybox-$release-linux-$arch.config" || die "the config has no $o"
done
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
bb=$work/root/bin/busybox
sh "$CHECK_STATIC" "$bb"
line=$("$bb" --version)
echo "$line" | grep -Eq "^BusyBox v$version_re " || die "busybox reports '$line', not v$version"
echo "check: busybox: $line"

# shellcheck disable=SC2016 # the shell of busybox expands it.
out=$("$bb" sh -c 'i=0; while [ "$i" -lt 5 ]; do i=$((i + 1)); done; echo "$i"')
[ "$out" = 5 ] || die "busybox sh gives '$out'"
out=$(printf 'b\na\nb\n' | "$bb" sort -u | "$bb" tr '\n' ' ')
[ "$out" = "a b " ] || die "busybox sort and tr give '$out'"
out=$(printf 'abc' | "$bb" sha256sum | "$bb" cut -d ' ' -f 1)
[ "$out" = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad ] || die "busybox sha256sum gives '$out'"
"$bb" wget --help > /dev/null 2>&1 || die "busybox has no wget"
"$bb" --list | grep -qx tc || die "busybox has no applet tc"
"$bb" tc --help 2>&1 | grep -q 'qdisc|class|filter' || die "busybox tc gives no usage"
echo "check: busybox runs sh, sort, tr, sha256sum and has wget and tc"

if command -v docker > /dev/null 2>&1; then
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/busybox --version)
    echo "$line" | grep -Eq "^BusyBox v$version_re " || die "busybox in a scratch container reports '$line'"
    out=$(docker run --rm --network none "$image" /bin/busybox sh -c 'echo $((6 * 7))')
    [ "$out" = 42 ] || die "busybox sh in a scratch container gives '$out'"
    echo "check: busybox in a scratch container: $line"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/busybox-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: busybox $release linux-$arch: the assets pass"
