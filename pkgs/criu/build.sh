#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static criu in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of criu and of each [[dep]]. /out/dist:
#   criu-RELEASE-linux-ARCH.tar.gz  ./bin/criu
#   criu-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   criu-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# protoc and protoc-gen-c (protobuf-c-compiler) write the C code of the
# image schemas; protobuf-dev has google/protobuf/descriptor.proto. libnl
# needs bison and flex. perl writes the syscall tables of compel (gen-syscalls.pl;
# not on x86).
start protobuf protobuf-dev protobuf-c-compiler bash bison flex perl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ac protobuf-c --disable-protoc CFLAGS="-O2 -fPIC"
dep_ac libnl --disable-cli --disable-debug CFLAGS="-O2 -fPIC"
dep_ac libnet --disable-doxygen-doc --disable-samples CFLAGS="-O2 -fPIC"
# libcap: the header sys/capability.h only (criu links no libcap).
dep_libcap
dep_ac util-linux --disable-all-programs --enable-libuuid --disable-nls --without-python \
    --without-systemd --without-udev CFLAGS="-O2 -fPIC"
dep_lz4

# criu: the program only (no crit, no libcriu, no plugins, no manual).
# musl 1.2.4 gives the LFS64 names (off64_t, struct rlimit64) only with
# _LARGEFILE64_SOURCE. WRAPFLAGS goes to the link of criu and compel
# only (nmk removes -Wl, from LDFLAGS): GNU ld writes the map of each link
# to /work/maps/. No GnuTLS, no libbsd, no libnftables, no SELinux, no
# libbpf, no libdrm: none of them is in the container.
# armv6 and armv7: the static-pie link of criu stops at "read-only segment
# has dynamic relocations" (reproduce: build for armv7 with -static only);
# there criu links as a static program with no PIE.
cd "$tree"
export WRAPFLAGS="-Wl,-Map=/work/maps/"
c_static=-static
case $PKG_ARCH in armv6 | armv7) c_static="-static -no-pie" ;; esac
LDFLAGS="$LDFLAGS $c_static" make -j"$(nproc)" V=1 USERCFLAGS="$CPPFLAGS -D_LARGEFILE64_SOURCE" \
    PKG_CONFIG="$PKG_CONFIG" criu
cd /
cp "$tree/criu/criu" /work/stage/bin/criu
rm -f /work/maps/compel.map
stage_check
b=/work/stage/bin
line=$($b/criu --version | head -n1)
[ "$line" = "Version: $PKG_VERSION" ] || die "criu --version gives '$line'"
pack criu /work/stage
linked dep:protobuf-c dep:libnl dep:libnet dep:util-linux dep:lz4
finish
