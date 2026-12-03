#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static iperf3 in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of iperf3 and of each [[dep]]. /out/dist:
#   iperf3-RELEASE-linux-ARCH.tar.gz  ./bin/iperf3
#   iperf3-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   iperf3-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start perl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_openssl

# iperf3: the static libiperf in the program, OpenSSL for the RSA
# authentication of users (--rsa-public-key-path, --username), no SCTP
# (lksctp-tools is not a [[dep]]). libtool links with -all-static; GNU ld
# writes the map of the link to /work/maps/iperf3.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --with-openssl="$deps/openssl" --without-sctp \
    LIBS="$(pkgconf --static --libs-only-l openssl)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/src/iperf3" /work/stage/bin/iperf3
stage_check
b=/work/stage/bin
line=$($b/iperf3 --version | head -n1)
case $line in "iperf $PKG_VERSION "*) ;; *) die "iperf3 --version gives '$line'" ;; esac
$b/iperf3 --version | grep -q 'authentication' || die "iperf3 has no authentication"
pack iperf3 /work/stage
linked dep:openssl
finish
