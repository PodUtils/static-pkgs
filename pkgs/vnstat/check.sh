#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of vnStat on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/vnstat/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/vnstat and vnstatd, each a static ELF. Each
# program reports the version of pkg.toml. vnstatd makes a database in a
# new directory, vnstat adds the loopback interface to it and shows it as
# JSON, and vnstat lists the interfaces of the host. vnstat reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members vnstat ./bin/vnstat ./bin/vnstatd
ck_static
b=$root/bin
ck_line "vnStat $version " "$b/vnstat" --version
ck_line "vnStat daemon $version " "$b/vnstatd" --version
mkdir "$work/db"
printf 'DatabaseDir "%s"\nUseLogging 0\n' "$work/db" > "$work/vnstat.conf"
"$b/vnstatd" --config "$work/vnstat.conf" --initdb --noadd > /dev/null || die "vnstatd --initdb fails"
[ -s "$work/db/vnstat.db" ] || die "vnstatd makes no database"
"$b/vnstat" --config "$work/vnstat.conf" --add -i lo --force > /dev/null || die "vnstat --add fails"
"$b/vnstat" --config "$work/vnstat.conf" --json | grep -q '"name":"lo"' || die "vnstat --json fails"
"$b/vnstat" --iflist | grep -q '^Available interfaces:' || die "vnstat --iflist fails"
echo "check: vnstatd makes a database; vnstat adds, shows and lists interfaces"
ck_scratch "vnStat $version " /bin/vnstat --version
ck_end
