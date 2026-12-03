#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of net-tools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/net-tools/check.sh DIST RELEASE ARCH
#
# The archive holds each program of net-tools in ./bin, each a static ELF,
# and the links of hostname. The programs report the version of pkg.toml.
# ifconfig, netstat, route, arp and hostname show the state of the host.
# ifconfig shows the loopback interface in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members net-tools ./bin/arp ./bin/hostname ./bin/ifconfig ./bin/ipmaddr ./bin/iptunnel ./bin/mii-tool ./bin/nameif ./bin/netstat ./bin/plipconfig ./bin/rarp ./bin/route ./bin/slattach ./bin/dnsdomainname ./bin/domainname ./bin/nisdomainname ./bin/ypdomainname
ck_static
b=$root/bin
for p in arp hostname ifconfig ipmaddr iptunnel mii-tool nameif netstat plipconfig rarp route slattach; do
    ck_line "$version" "$b/$p" -V
done
"$b/ifconfig" lo | grep -q 'inet 127.0.0.1' || die "ifconfig lo fails"
"$b/ifconfig" -a | grep -q '^lo' || die "ifconfig -a fails"
"$b/netstat" -tln > /dev/null || die "netstat -tln fails"
"$b/netstat" -s > /dev/null || die "netstat -s fails"
"$b/route" -n | grep -q '^Kernel IP routing table' || die "route -n fails"
"$b/arp" -n > /dev/null || die "arp -n fails"
[ "$("$b/hostname")" = "$(cat /proc/sys/kernel/hostname)" ] || die "hostname fails"
echo "check: ifconfig, netstat, route, arp and hostname run"
ck_scratch "lo: flags=" /bin/ifconfig lo
ck_end
