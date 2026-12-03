#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of virtiofsd on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/virtiofsd/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/virtiofsd, a static ELF that reports the
# version of pkg.toml. virtiofsd gives its vhost-user capabilities (the
# type fs), and with no root (--sandbox none) it listens on a vhost-user
# socket for a directory and stops on SIGTERM. virtiofsd reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members virtiofsd ./bin/virtiofsd
ck_static
b=$root/bin/virtiofsd
ck_line "virtiofsd $version" "$b" --version
"$b" --print-capabilities | grep -q '"fs"' || die "virtiofsd --print-capabilities gives no type fs"
"$b" --help | grep -q -- '--seccomp' || die "virtiofsd --help has no --seccomp"
mkdir "$work/share"
"$b" --socket-path="$work/vfs.sock" --shared-dir="$work/share" --sandbox=none --log-level=error &
pid=$!
n=0
while [ ! -S "$work/vfs.sock" ]; do
    n=$((n + 1))
    if [ "$n" -gt 100 ] || ! kill -0 "$pid" 2> /dev/null; then
        kill "$pid" 2> /dev/null || true
        die "virtiofsd makes no socket $work/vfs.sock"
    fi
    sleep 0.1
done
kill "$pid"
wait "$pid" || true
echo "check: virtiofsd listens on a vhost-user socket for a directory"
ck_scratch "virtiofsd $version" /bin/virtiofsd --version
ck_end
