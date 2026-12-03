#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of iperf3 on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/iperf3/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/iperf3, a static ELF. iperf3 reports the version
# of pkg.toml and the authentication feature (OpenSSL). A server and a
# client run a test of 1 second over the loopback interface. iperf3
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members iperf3 ./bin/iperf3
ck_static
b=$root/bin
ck_line "iperf $version " "$b/iperf3" --version
"$b/iperf3" --version | grep -q 'authentication' || die "iperf3 has no authentication"
"$b/iperf3" -s -1 -p 25201 -B 127.0.0.1 > "$work/s.txt" 2>&1 &
sp=$!
n=0
until "$b/iperf3" -c 127.0.0.1 -p 25201 -t 1 > "$work/c.txt" 2>&1 || [ "$n" -ge 10 ]; do
    sleep 1
    n=$((n + 1))
done
wait "$sp" || true
grep -q 'receiver' "$work/c.txt" || { cat "$work/c.txt" >&2; die "the iperf3 client fails"; }
echo "check: an iperf3 server and client run a test over the loopback interface"
ck_scratch "iperf $version " /bin/iperf3 --version
ck_end
