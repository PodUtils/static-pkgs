#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of cronie on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/cronie/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/crond, crontab, cronnext and anacron, static
# ELF files that report the version of pkg.toml. crontab -T takes a good
# crontab and refuses a bad one; cronnext gives the next time of a job
# (03:15 UTC after the time 0); anacron runs the job of an anacrontab in
# a spool directory of the check. crond reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members cronie ./bin/crond ./bin/crontab ./bin/cronnext ./bin/anacron
ck_static
b=$root/bin
for p in crond crontab cronnext; do
    ck_line "cronie $version" "$b/$p" -V
done
ck_line "Anacron from project cronie $version" "$b/anacron" -V
printf '%s\n' '15 3 * * * echo hi' > "$work/good.cron"
printf '%s\n' '61 3 * * * echo hi' > "$work/bad.cron"
# As root: crontab of a user needs an entry in cron.allow.
ck_root "$b/crontab" -T "$work/good.cron" > /dev/null || die "crontab -T refuses a good crontab"
if ck_root "$b/crontab" -T "$work/bad.cron" > /dev/null 2>&1; then die "crontab -T takes a bad crontab"; fi
TZ=UTC "$b/cronnext" -s -t 0 -c "$work/good.cron" | grep -qx 'next: 11700' ||
    die "cronnext does not give 11700 (03:15 UTC) for the job"
mkdir "$work/spool"
printf '%s\n' 'SHELL=/bin/sh' "1 0 tst touch $work/ran" > "$work/anacrontab"
"$b/anacron" -T -t "$work/anacrontab" -S "$work/spool" || die "anacron -T refuses a good anacrontab"
"$b/anacron" -d -f -n -s -t "$work/anacrontab" -S "$work/spool" > /dev/null 2>&1 || die "anacron fails"
if [ ! -f "$work/ran" ] || [ ! -f "$work/spool/tst" ]; then die "anacron does not run the job"; fi
echo "check: crontab -T, cronnext and anacron run"
ck_scratch "cronie $version" /bin/crond -V
ck_end
