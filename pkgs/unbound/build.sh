#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static Unbound in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of unbound and of each [[dep]]. /out/dist:
#   unbound-RELEASE-linux-ARCH.tar.gz  ./bin/unbound, ./bin/unbound-anchor, ./bin/unbound-checkconf, ./bin/unbound-control, ./bin/unbound-host
#   unbound-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   unbound-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl bison flex
# The release script of unbound runs autoreconf and writes the date and
# the version into doc/; these files of the tarball differ from the commit.
TREE_DIFF_OK='aclocal.m4|config.guess|config.sub|configure|install-sh|ltmain.sh|doc/README|doc/.*\.in'
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_openssl
dep_ac libevent --disable-openssl --disable-samples --disable-libevent-regress --disable-debug-mode CFLAGS="-O2 -fPIC"
dep_expat
dep_ac nghttp2 --enable-lib-only CFLAGS="-O2 -fPIC"

# unbound: the TLS of OpenSSL (DNS over TLS, DNS over HTTPS with nghttp2),
# libevent, expat (unbound-anchor), the subnet module, TCP Fast Open; the
# paths /etc/unbound/unbound.conf and /run/unbound.pid. No dnscrypt
# (libsodium), no Python, no Redis. GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-shared --enable-static \
    --enable-fully-static --with-ssl="$deps/openssl" --with-libevent="$deps/libevent" \
    --with-libexpat="$deps/expat" --with-libnghttp2="$deps/nghttp2" --enable-subnet \
    --enable-tfo-client --enable-tfo-server --with-pthreads --with-pidfile=/run/unbound.pid \
    --with-conf-file=/etc/unbound/unbound.conf --with-rootkey-file=/etc/unbound/root.key \
    LDFLAGS="$LDFLAGS -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/unbound" /work/stage/bin/unbound
cp "$tree/unbound-anchor" /work/stage/bin/unbound-anchor
cp "$tree/unbound-checkconf" /work/stage/bin/unbound-checkconf
cp "$tree/unbound-control" /work/stage/bin/unbound-control
cp "$tree/unbound-host" /work/stage/bin/unbound-host
stage_check
b=/work/stage/bin
$b/unbound -V | head -n 3
$b/unbound -V | grep -qx "Version $PKG_VERSION" || die "unbound -V is not $PKG_VERSION"
$b/unbound -V | grep -q 'with-libnghttp2' || die "unbound has no nghttp2"
printf 'server:\n  interface: 127.0.0.1\n  port: 5353\n  do-daemonize: no\n  username: ""\n  chroot: ""\n  directory: "/work"\n' > /work/u.conf
$b/unbound-checkconf /work/u.conf | grep -q 'no errors' || die "unbound-checkconf fails"
pack unbound /work/stage
linked dep:openssl dep:libevent dep:expat dep:nghttp2
finish
