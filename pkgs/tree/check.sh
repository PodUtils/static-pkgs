#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of tree on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/tree/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/tree, a static ELF that reports the version of
# pkg.toml. tree lists a tree of a test as text and as JSON. tree reports
# its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members tree ./bin/tree
ck_static
b=$root/bin
ck_line "tree v$version " "$b/tree" --version
mkdir -p "$work/t/a/b"
touch "$work/t/a/b/f"
[ "$("$b/tree" --noreport -i "$work/t" | tr '\n' ' ')" = "$work/t a b f " ] || die "tree lists the tree in another way"
"$b/tree" -J "$work/t" | grep -q '"name":"f"' || die "tree -J gives no JSON"
echo "check: tree lists a tree as text and as JSON"
ck_scratch "tree v$version " /bin/tree --version
ck_end
