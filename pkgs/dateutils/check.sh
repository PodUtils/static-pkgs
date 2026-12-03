#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of dateutils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/dateutils/check.sh DIST RELEASE ARCH
#
# The archive holds each tool of dateutils in ./bin, each a static ELF, and
# the short links d*. Each tool reports the version of pkg.toml. dateadd,
# datediff, dateseq, dateconv, dateround, datetest, datesort, dategrep,
# datezone and strptime run. dateadd reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members dateutils ./bin/dateadd ./bin/dateconv ./bin/datediff ./bin/dategrep ./bin/dateround ./bin/dateseq ./bin/datesort ./bin/datetest ./bin/datezone ./bin/strptime ./bin/dadd ./bin/dconv ./bin/ddiff ./bin/dgrep ./bin/dround ./bin/dseq ./bin/dsort ./bin/dtest ./bin/dzone
ck_static
b=$root/bin
for p in dateadd dateconv datediff dategrep dateround dateseq datesort datetest datezone strptime dadd; do
    ck_line "$version" "$b/$p" --version
done
[ "$("$b/dateadd" 2026-01-31 +1d)" = 2026-02-01 ] || die "dateadd fails"
[ "$("$b/datediff" 2026-01-01 2026-03-01)" = 59 ] || die "datediff fails"
[ "$("$b/dateseq" 2026-01-01 2026-01-03 | tr '\n' ' ')" = "2026-01-01 2026-01-02 2026-01-03 " ] || die "dateseq fails"
[ "$("$b/dateconv" -i '%d.%m.%Y' 03.12.2026)" = 2026-12-03 ] || die "dateconv fails"
[ "$("$b/dateround" 2026-12-03 Mon)" = 2026-12-07 ] || die "dateround fails"
"$b/datetest" 2026-12-03 --gt 2026-01-01 || die "datetest fails"
[ "$(printf '2026-02-01\n2026-01-01\n' | "$b/datesort" | head -n1)" = 2026-01-01 ] || die "datesort fails"
[ "$(printf 'a 2026-02-01\nb 2025-01-01\n' | "$b/dategrep" '>=2026-01-01')" = 'a 2026-02-01' ] || die "dategrep fails"
"$b/datezone" 2026-12-03T12:00:00 > /dev/null || die "datezone fails"
[ "$("$b/strptime" -i '%Y%m%d' 20261203)" = 2026-12-03 ] || die "strptime fails"
echo "check: each tool of dateutils runs"
ck_scratch "$version" /bin/dateadd --version
ck_end
