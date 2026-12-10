#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of criu on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/criu/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/criu, a static ELF that reports the version of
# pkg.toml. As root on a native host (not qemu-user), the check records
# the output of `criu check` and `criu check --all` (a missing feature of
# the kernel of the runner is not a fault; a crash is), then dumps a
# sleeping process and restores it. With no root, or a kernel that
# refuses the dump, it tells the exact reason and skips that step. criu
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members criu ./bin/criu
ck_static
c=$root/bin/criu
ck_line "Version: $version" "$c" --version
ck_scratch "Version: $version" /bin/criu --version

# A crash is a signal (exit code above 128); criu gives 1 for a missing
# feature or a refused operation.
ck_crash() {
    [ "$1" -lt 128 ] || { cat "$2" >&2; die "criu $3 crashes with exit $1"; }
}
emulate=$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)
if [ -n "$emulate" ]; then
    echo "check: qemu-$emulate runs criu on this runner (no ptrace of qemu-user): skip criu check, dump and restore"
    ck_end
    exit 0
fi
rc=0
ck_root "$c" check > "$work/check.out" 2>&1 || rc=$?
if [ "$rc" = 77 ]; then
    echo "check: no root and no sudo: skip criu check, dump and restore"
    ck_end
    exit 0
fi
ck_crash "$rc" "$work/check.out" check
sed 's/^/check: criu check: /' "$work/check.out"
echo "check: criu check gives exit $rc"
rc=0
ck_root "$c" check --all > "$work/all.out" 2>&1 || rc=$?
ck_crash "$rc" "$work/all.out" "check --all"
sed 's/^/check: criu check --all: /' "$work/all.out"
echo "check: criu check --all gives exit $rc"

# Dump a sleeping process (a new session, no terminal), then restore it
# (detached) and check that the restored process has the same PID.
mkdir "$work/img"
setsid sleep 600 < /dev/null > /dev/null 2>&1 &
pid=$!
sleep 1
rc=0
ck_root "$c" dump -t "$pid" -D "$work/img" -o dump.log -v4 > "$work/dump.out" 2>&1 || rc=$?
if [ "$rc" != 0 ]; then
    ck_crash "$rc" "$work/dump.out" dump
    kill "$pid" 2> /dev/null || true
    ck_root tail -n 15 "$work/img/dump.log" | sed 's/^/check: dump.log: /' || true
    echo "check: the kernel or the runner refuses criu dump (exit $rc, the log above): skip the restore"
    ck_root rm -rf "$work/img"
    ck_end
    exit 0
fi
wait "$pid" 2> /dev/null || true
! kill -0 "$pid" 2> /dev/null || die "the process $pid runs after criu dump"
echo "check: criu dump of the process $pid passes"
rc=0
ck_root "$c" restore -D "$work/img" -d -o restore.log -v4 > "$work/restore.out" 2>&1 || rc=$?
if [ "$rc" != 0 ]; then
    ck_crash "$rc" "$work/restore.out" restore
    ck_root tail -n 15 "$work/img/restore.log" >&2 || true
    die "criu restore fails with exit $rc (the log above)"
fi
ck_root kill -0 "$pid" || die "no process $pid after criu restore"
grep -q '^sleep' "/proc/$pid/comm" || die "the process $pid after criu restore is not sleep"
ck_root kill "$pid"
echo "check: criu restore of the process $pid passes"
ck_root rm -rf "$work/img"
ck_end
