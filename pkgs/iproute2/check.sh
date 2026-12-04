#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of iproute2 on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/iproute2/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of iproute2 in ./bin, each a static ELF.
# ip, ss, tc, bridge, devlink and rdma report the version of pkg.toml. ip
# shows the loopback link and its address, ss lists the sockets, tc shows
# the queue of the loopback. ip reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members iproute2 ./bin/bridge ./bin/dcb ./bin/devlink ./bin/dpll ./bin/genl ./bin/ifstat ./bin/ip \
    ./bin/lnstat ./bin/netshaper ./bin/nstat ./bin/rdma ./bin/rtacct ./bin/rtmon ./bin/ss ./bin/tc \
    ./bin/tipc ./bin/vdpa
ck_static
b=$root/bin
for p in ip ss tc bridge devlink rdma; do
    ck_line "$version" "$b/$p" -V
done
"$b/ip" -o link show lo | grep -q 'lo:' || die "ip link show lo fails"
"$b/ip" addr show lo | grep -q '127.0.0.1' || die "ip addr show lo fails"
"$b/ss" -ltn > /dev/null || die "ss fails"
# tc under qemu-user: "Cannot open netlink socket: Protocol not supported".
if [ -n "$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)" ]; then
    echo "check: tc qdisc show: skip under qemu-user ($arch)"
else
    "$b/tc" qdisc show dev lo > /dev/null || die "tc qdisc show fails"
fi
echo "check: ip, ss and tc read the loopback"
ck_scratch "iproute2-$version" /bin/ip -V
ck_end
