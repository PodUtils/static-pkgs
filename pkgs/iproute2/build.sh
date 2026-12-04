#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static iproute2 in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of iproute2 and its signature, and the
# tarballs of libmnl and libcap. /out/dist:
#   iproute2-RELEASE-linux-ARCH.tar.gz  ./bin/PROGRAM for each program
#   iproute2-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   iproute2-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start bison flex perl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libmnl
dep_libcap

# iproute2: libmnl (devlink, rdma, dcb, vdpa, the extended errors of
# netlink) and libcap; no libbpf, libelf, SELinux or Berkeley DB (arpd).
# The configuration of /etc/iproute2 and /usr/share/iproute2. GNU ld
# writes the map of each link to /work/maps/PROGRAM.map. Some programs
# compile and link in one step: -save-temps=obj keeps their objects for
# the map.
cd "$tree"
./configure --prefix=/usr --libbpf_force off --color auto
cat config.mk
grep -q 'HAVE_MNL:=y' config.mk || die "configure finds no libmnl"
grep -q 'HAVE_CAP:=y' config.mk || die "configure finds no libcap"
make -j"$(nproc)" SHARED_LIBS=n PREFIX=/usr CONF_USR_DIR=/usr/share/iproute2 CONF_ETC_DIR=/etc/iproute2 \
    LDFLAGS="$LDFLAGS -static -save-temps=obj -Wl,-Map=/work/maps/"
make DESTDIR=/work/dst SHARED_LIBS=n PREFIX=/usr SBINDIR=/usr/sbin install
cd /
find /work/dst/usr/sbin -type f | sort > /work/progs.txt
while read -r f; do
    [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
    cp "$f" /work/stage/bin/
done < /work/progs.txt
ls /work/stage/bin
stage_check
b=/work/stage/bin
line=$($b/ip -V)
case $line in *"iproute2-$PKG_VERSION"*) ;; *) die "ip -V gives '$line'" ;; esac
$b/ip -o link show lo | grep -q 'lo:' || die "ip link show lo fails"
$b/ip addr show lo | grep -q '127.0.0.1' || die "ip addr show lo fails"
$b/ss -l -n > /dev/null || die "ss fails"
# tc under qemu-user: "Cannot open netlink socket: Protocol not supported".
case $PKG_ARCH in
    amd64 | arm64 | i686) $b/tc qdisc show dev lo > /dev/null || die "tc qdisc show fails" ;;
    *) say "tc qdisc show: skip under qemu-user ($PKG_ARCH)" ;;
esac
$b/bridge -V | grep -q "$PKG_VERSION" || die "bridge -V fails"
pack iproute2 /work/stage
linked dep:libmnl dep:libcap
finish
