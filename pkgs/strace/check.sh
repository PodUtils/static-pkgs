#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of strace on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/strace/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/strace, a static ELF that reports the version of
# pkg.toml. strace traces the open of a file by a command and counts its system
# calls, when the host allows ptrace. strace reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members strace ./bin/strace
ck_static
b=$root/bin
ck_line "strace -- version $version" "$b/strace" -V
if "$b/strace" -o "$work/t" -e trace=%file cat "$work/t0" 2> /dev/null; [ -s "$work/t" ]; then
    echo hello > "$work/f"
    "$b/strace" -f -e trace=%file -o "$work/trace" cat "$work/f" > /dev/null
    grep -q "\"$work/f\"" "$work/trace" || die "strace does not trace the open of a file"
    "$b/strace" -c -o "$work/count" true
    grep -q 'total' "$work/count" || die "strace -c counts nothing"
    echo "check: strace traces the open of a file and counts system calls"
else
    echo "check: the host does not allow ptrace: skip the trace test"
fi
ck_scratch "strace -- version $version" /bin/strace -V
ck_end
