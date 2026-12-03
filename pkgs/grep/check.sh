#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU grep on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/grep/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/grep, a static ELF that reports the version of
# pkg.toml. grep matches basic, extended (-E), fixed (-F) and Perl (-P)
# patterns. grep reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members grep ./bin/grep
ck_static
b=$root/bin
ck_line "grep (GNU grep) $version" "$b/grep" --version
printf 'a1\nb22\nc333\nd.d\n' > "$work/f"
[ "$("$b/grep" -c 'b2*' "$work/f")" = 1 ] || die "grep does not match a basic pattern"
[ "$("$b/grep" -cE '^(a|c)[0-9]+$' "$work/f")" = 2 ] || die "grep -E does not match"
[ "$("$b/grep" -cF '.' "$work/f")" = 1 ] || die "grep -F does not match"
[ "$("$b/grep" -oP '(?<=c)\d+' "$work/f")" = 333 ] || die "grep -P does not match a lookbehind"
echo "check: grep matches basic, extended, fixed and Perl patterns"
ck_scratch "grep (GNU grep) $version" /bin/grep --version
ck_end
