#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of earlyoom on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/earlyoom/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/earlyoom, a static ELF that reports the version
# of pkg.toml. earlyoom reads the memory of the host once (-d -r 0 and a
# stop after its first report). earlyoom reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members earlyoom ./bin/earlyoom
ck_static
b=$root/bin
ck_line "earlyoom v$version" "$b/earlyoom" -h
if [ -r /proc/meminfo ]; then
    timeout 3 "$b/earlyoom" -r 1 > "$work/e.log" 2>&1 || true
    grep -q 'mem avail' "$work/e.log" || { cat "$work/e.log" >&2; die "earlyoom reads no memory"; }
    echo "check: earlyoom reads the memory of the host"
fi
ck_scratch "earlyoom v$version" /bin/earlyoom -h
ck_end
