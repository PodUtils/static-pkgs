#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static net-tools in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of net-tools and of each [[dep]]. /out/dist:
#   net-tools-RELEASE-linux-ARCH.tar.gz  ./bin/arp, ./bin/hostname, ./bin/ifconfig, ./bin/ipmaddr, ./bin/iptunnel, ./bin/mii-tool, ./bin/nameif, ./bin/netstat, ./bin/plipconfig, ./bin/rarp, ./bin/route, ./bin/slattach, ./bin/dnsdomainname, ./bin/domainname, ./bin/nisdomainname, ./bin/ypdomainname
#   net-tools-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   net-tools-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start bash
pkg_source
apply_patches

# net-tools: configure.sh (a bash script) takes the defaults of config.in (each protocol family and hardware
# type of a usual Linux host, IPv6, the statistics of netstat, the
# programs arp, rarp, hostname, iptunnel, ipmaddr, mii-tool, plipconfig
# and slattach), no NLS. The patch adds -V to nameif. GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
yes '' | ./configure.sh config.in > /dev/null
LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" make -j"$(nproc)"
cd /
cp "$tree/arp" /work/stage/bin/arp
cp "$tree/hostname" /work/stage/bin/hostname
cp "$tree/ifconfig" /work/stage/bin/ifconfig
cp "$tree/ipmaddr" /work/stage/bin/ipmaddr
cp "$tree/iptunnel" /work/stage/bin/iptunnel
cp "$tree/mii-tool" /work/stage/bin/mii-tool
cp "$tree/nameif" /work/stage/bin/nameif
cp "$tree/netstat" /work/stage/bin/netstat
cp "$tree/plipconfig" /work/stage/bin/plipconfig
cp "$tree/rarp" /work/stage/bin/rarp
cp "$tree/route" /work/stage/bin/route
cp "$tree/slattach" /work/stage/bin/slattach
ln -s hostname /work/stage/bin/dnsdomainname
ln -s hostname /work/stage/bin/domainname
ln -s hostname /work/stage/bin/nisdomainname
ln -s hostname /work/stage/bin/ypdomainname
stage_check
b=/work/stage/bin
line=$($b/ifconfig --version 2>&1 | head -n1)
[ "$line" = "net-tools $PKG_VERSION" ] || die "ifconfig --version gives '$line'"
$b/ifconfig lo | grep -q 'inet 127.0.0.1' || die "ifconfig lo fails"
pack net-tools /work/stage
linked
finish
