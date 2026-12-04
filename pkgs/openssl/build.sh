#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static openssl command in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of OpenSSL and its signature, and the
# source of each [[dep]] (zlib, zstd, brotli). /out/dist:
#   openssl-RELEASE-linux-ARCH.tar.gz   ./bin/openssl
#   openssl-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   openssl-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl cmake samurai
pkg_source
dep_zlib
dep_zstd
dep_cmake brotli -DBROTLI_DISABLE_TESTS=ON -DBROTLI_BUILD_TOOLS=OFF

# OpenSSL: the providers (default, legacy, base) in libcrypto
# (no-module), the configuration and CA files of /etc/ssl (OPENSSLDIR),
# KTLS, the old algorithms (MD2, RC5, weak ciphers) for tests of old
# peers, and the certificate compression of zlib, brotli and zstd. GNU ld
# writes the map of the link to /work/maps/openssl.map.
# enable-ec_nistp_64_gcc_128 needs __int128 and a little-endian host: not
# on i686, armv7, armv6 and s390x.
# Configure takes -static as no-pic and no-threads: then i686 links the
# assembly of CAST, which is not PIC, into a static-pie. -static-pie
# keeps PIC and threads.
nistp=
case $PKG_ARCH in i686 | armv7 | armv6 | s390x) ;; *) nistp=enable-ec_nistp_64_gcc_128 ;; esac
cd "$tree"
# shellcheck disable=SC2086 # nistp is empty or one word.
./Configure --prefix=/usr --libdir=lib --openssldir=/etc/ssl no-shared no-tests no-docs \
    no-module enable-ktls $nistp enable-md2 enable-rc5 \
    enable-weak-ssl-ciphers zlib --with-zlib-include="$deps/zlib/include" \
    --with-zlib-lib="$deps/zlib/lib" enable-brotli --with-brotli-include="$deps/brotli/include" \
    --with-brotli-lib="$deps/brotli/lib" enable-zstd --with-zstd-include="$deps/zstd/include" \
    --with-zstd-lib="$deps/zstd/lib" -static-pie -Wl,-Map=/work/maps/ "$(openssl_target)"
# Configure must keep PIC and threads (-static-pie, not -static).
perl -I. -Mconfigdata -e 'exit(exists $disabled{threads} || exists $disabled{pic})' ||
    die "Configure disabled threads or pic"
make -j"$(nproc)"
make DESTDIR=/work/dst install_sw
cd /
cp /work/dst/usr/bin/openssl /work/stage/bin/
stage_check
o=/work/stage/bin/openssl
line=$($o version)
case $line in "OpenSSL $PKG_VERSION "*) ;; *) die "openssl version gives '$line'" ;; esac
$o version -a
$o version -a | grep -q 'OPENSSLDIR: "/etc/ssl"' || die "OPENSSLDIR is not /etc/ssl"
$o list -providers -provider legacy -provider default | grep -q legacy || die "no legacy provider"
$o version -a | grep -i 'compiler' | grep -q 'ZLIB\|zlib' || say "the compiler line names no zlib"
$o req -x509 -newkey ed25519 -nodes -keyout /work/k.pem -out /work/c.pem -subj /CN=t -days 1
$o x509 -in /work/c.pem -noout -subject | grep -q 'CN *= *t' || die "openssl makes no certificate"
echo hello | $o dgst -sha3-256 > /dev/null || die "openssl has no SHA3"
pack openssl /work/stage
linked dep:zlib dep:zstd dep:brotli
finish
