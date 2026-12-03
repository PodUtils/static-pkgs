#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU awk on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/gawk/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/gawk, a static ELF, and the link awk. gawk
# reports the version of pkg.toml, runs a program with arrays, regular
# expressions and printf, and big numbers with -M when it has MPFR. gawk
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members gawk ./bin/gawk ./bin/awk
ck_static
b=$root/bin
ck_line "GNU Awk $version" "$b/gawk" --version
ck_line "GNU Awk $version" "$b/awk" --version
got=$(printf 'a 1\nb 2\na 3\n' | "$b/gawk" '{ s[$1] += $2 } END { printf "%d-%d", s["a"], s["b"] }')
[ "$got" = 4-2 ] || die "gawk gives '$got'"
[ "$(echo abcabc | "$b/gawk" '{ gsub(/b+/, "X"); print }')" = aXcaXc ] || die "gawk gsub fails"
if "$b/gawk" --version | grep -q 'MPFR'; then
    [ "$("$b/gawk" -M 'BEGIN { print 2^100 }')" = 1267650600228229401496703205376 ] || die "gawk -M fails"
    echo "check: gawk -M computes 2^100"
fi
echo "check: gawk runs arrays, gsub and printf"
ck_scratch "GNU Awk $version" /bin/gawk --version
ck_end
