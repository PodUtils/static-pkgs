#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of psmisc on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/psmisc/check.sh DIST RELEASE ARCH
#
# The archive holds killall, fuser, pstree, prtstat, peekfd and pslog in
# ./bin, each a static ELF. Each program reports the version of pkg.toml.
# pstree, prtstat, fuser and killall run on a child process. pstree
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
# peekfd: on amd64 and arm64 always; on another host when psmisc builds it.
pk=
if [ "$arch" = amd64 ] || [ "$arch" = arm64 ] || [ -e "$root/bin/peekfd" ]; then pk=peekfd; fi
# shellcheck disable=SC2086 # pk is empty or one word.
ck_members psmisc ./bin/killall ./bin/fuser ./bin/pstree ./bin/prtstat ${pk:+./bin/$pk} ./bin/pslog
ck_static
b=$root/bin
for p in killall fuser pstree prtstat $pk pslog; do
    ck_line "$version" "$b/$p" -V
done
# A child process with a name of its own: a copy of sleep.
cp "$(command -v sleep)" "$work/pstestsleep"
"$work/pstestsleep" 0 || die "a copy of sleep does not run on this host"
"$work/pstestsleep" 30 &
sp=$!
"$b/pstree" -p $$ | grep -q "pstestsleep($sp)" || die "pstree does not show the child"
"$b/prtstat" "$sp" | grep -q 'pstestsleep' || die "prtstat fails"
"$b/fuser" "$work/pstestsleep" 2> /dev/null | grep -qw "$sp" || die "fuser does not find the child"
"$b/killall" -s TERM pstestsleep || die "killall fails"
rc=0
wait "$sp" || rc=$?
[ "$rc" -gt 128 ] || die "killall does not stop the child (exit $rc)"
echo "check: pstree, prtstat, fuser and killall run on a child process"
ck_scratch "pstree (PSmisc) $version" /bin/pstree -V
ck_end
