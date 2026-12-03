#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static OpenVPN in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of openvpn and of each [[dep]]. /out/dist:
#   openvpn-RELEASE-linux-ARCH.tar.gz  ./bin/openvpn
#   openvpn-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   openvpn-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start perl bison flex autoconf automake libtool
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_openssl
dep_ac lzo CFLAGS="-O2 -fPIC"
dep_lz4
dep_ac libnl --disable-cli --disable-debug CFLAGS="-O2 -fPIC"
dep_libcap_ng

# OpenVPN: OpenSSL, the data channel offload of the kernel (ovpn-dco, with
# libnl-genl and libcap-ng), LZO and LZ4, the management interface, NTLM
# proxies, fragments, port share, no plugins (a static program cannot load
# one), no PKCS#11 (pkcs11-helper), no systemd, no SELinux. libtool links
# with -all-static; GNU ld writes the map of the link to
# /work/maps/openvpn.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-shared --enable-static --disable-plugins \
    --disable-plugin-auth-pam --disable-plugin-down-root --enable-dco --enable-lzo --enable-lz4 \
    --with-crypto-library=openssl --disable-unit-tests \
    OPENSSL_CFLAGS="-I$deps/openssl/include" OPENSSL_LIBS="$(pkgconf --static --libs openssl)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/src/openvpn/openvpn" /work/stage/bin/openvpn
stage_check
b=/work/stage/bin
line=$($b/openvpn --version | head -n1)
case $line in "OpenVPN $PKG_VERSION "*"[DCO]"*) ;; *) die "openvpn --version gives '$line'" ;; esac
pack openvpn /work/stage
linked dep:openssl dep:lzo dep:lz4 dep:libnl dep:libcap-ng
finish
