#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of procps-ng on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/procps-ng/check.sh DIST RELEASE ARCH
#
# The archive holds each program of procps-ng in ./bin, each a static ELF.
# Each program reports the version of pkg.toml. ps, pgrep, free, uptime,
# vmstat, sysctl, pmap, pwdx, kill and top (batch) run. ps reports
# its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members procps-ng ./bin/ps ./bin/top ./bin/free ./bin/kill ./bin/pgrep ./bin/pidof ./bin/pmap ./bin/pwdx ./bin/slabtop ./bin/sysctl ./bin/tload ./bin/uptime ./bin/vmstat ./bin/w ./bin/watch ./bin/hugetop ./bin/pkill ./bin/pidwait
ck_static
b=$root/bin
for p in ps top free kill pgrep pkill pidof pidwait pmap pwdx slabtop sysctl tload uptime vmstat w watch hugetop; do
    ck_line "procps-ng $version" "$b/$p" --version
done
"$b/ps" -o pid,comm -p $$ | grep -q "^ *$$ " || die "ps does not show this shell"
sleep 30 &
sp=$!
"$b/pgrep" -x sleep | grep -qx "$sp" || die "pgrep does not find sleep"
[ "$("$b/pidof" -s sleep | grep -c "$sp")" -le 1 ] || die "pidof fails"
"$b/pmap" "$sp" | grep -q total || die "pmap fails"
"$b/pwdx" "$sp" | grep -q "^$sp: /" || die "pwdx fails"
"$b/kill" -TERM "$sp"
wait "$sp" || true
"$b/free" -m | grep -q '^Mem:' || die "free fails"
"$b/uptime" | grep -q 'load average' || die "uptime fails"
"$b/vmstat" 1 1 | grep -q 'procs' || die "vmstat fails"
"$b/sysctl" -n kernel.ostype | grep -qx Linux || die "sysctl fails"
TERM=xterm-256color TERMINFO_DIRS=/nonexistent "$b/top" -b -n 1 | grep -q '^Tasks:' || die "top -b fails"
[ "$(TERM=dumb "$b/watch" -g -n 0.1 -t -x false 2>&1; echo $?)" != "" ] || die "watch fails"
echo "check: ps, pgrep, pidof, pmap, pwdx, kill, free, uptime, vmstat, sysctl and top run"
ck_scratch "procps-ng $version" /bin/ps --version
ck_end
