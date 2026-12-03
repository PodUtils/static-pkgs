#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU sed on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/sed/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/sed, a static ELF that reports the version of
# pkg.toml. sed substitutes with basic and extended patterns and edits a
# file in place. sed reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members sed ./bin/sed
ck_static
b=$root/bin
ck_line "sed (GNU sed) $version" "$b/sed" --version
[ "$(echo abc | "$b/sed" 's/b*c$/X/')" = aX ] || die "sed does not substitute"
[ "$(echo abc | "$b/sed" -E 's/(a)(b)/\2\1/')" = bac ] || die "sed -E does not substitute"
printf '1\n2\n3\n' > "$work/f"
"$b/sed" -i '2d' "$work/f"
[ "$(tr -d '\n' < "$work/f")" = 13 ] || die "sed -i does not edit a file"
echo "check: sed substitutes and edits a file in place"
ck_scratch "sed (GNU sed) $version" /bin/sed --version
ck_end
