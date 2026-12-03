#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of iputils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/iputils/check.sh DIST RELEASE ARCH
#
# The archive holds ping, arping, tracepath and clockdiff in ./bin, each a
# static ELF. Each program reports the version of pkg.toml. ping sends one
# echo request to 127.0.0.1 (the step tells and skips when the host gives
# no ICMP socket to the user). ping reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members iputils ./bin/ping ./bin/arping ./bin/tracepath ./bin/clockdiff
ck_static
b=$root/bin
for p in ping arping tracepath clockdiff; do
    ck_line "iputils $version" "$b/$p" -V
done
if "$b/ping" -c 1 -W 5 127.0.0.1 > "$work/ping.txt" 2>&1; then
    grep -q '1 received' "$work/ping.txt" || die "ping 127.0.0.1 gives no reply"
    echo "check: ping 127.0.0.1 gets a reply"
else
    grep -qi 'permitted\|permission' "$work/ping.txt" || { cat "$work/ping.txt" >&2; die "ping 127.0.0.1 fails"; }
    echo "check: no ICMP socket for this user: skip the ping test"
fi
ck_scratch "iputils $version" /bin/ping -V
ck_end
