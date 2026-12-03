#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU diffutils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/diffutils/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/diff, cmp, diff3 and sdiff, each a static ELF
# that reports the version of pkg.toml. diff writes a unified diff, cmp
# finds the first difference, diff3 merges three files. diff reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members diffutils ./bin/diff ./bin/cmp ./bin/diff3 ./bin/sdiff
ck_static
b=$root/bin
for p in diff cmp diff3 sdiff; do
    ck_line "$p (GNU diffutils) $version" "$b/$p" --version
done
printf 'a\nb\nc\nd\ne\n' > "$work/o"
printf 'a\nB\nc\nd\ne\n' > "$work/m"
printf 'a\nb\nc\nd\nE\n' > "$work/y"
"$b/diff" -u "$work/o" "$work/m" | grep -q '^+B$' || die "diff -u gives no change"
"$b/cmp" "$work/o" "$work/m" | grep -q 'differ: char 3, line 2' || die "cmp finds no difference"
[ "$("$b/diff3" -m --diff-program="$b/diff" "$work/m" "$work/o" "$work/y" | tr -d '\n')" = aBcdE ] ||
    die "diff3 does not merge"
echo "check: diff, cmp and diff3 run"
ck_scratch "diff (GNU diffutils) $version" /bin/diff --version
ck_end
