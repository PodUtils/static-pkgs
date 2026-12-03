#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static curl in the pinned Alpine container (scripts/build.sh
# starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of curl and its signature, and the source
# of each [[dep]]. /out/dist:
#   curl-RELEASE-linux-ARCH.tar.gz      ./bin/curl
#   curl-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   curl-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl cmake samurai
# The release script of curl (maketgz) writes the version and the date of
# the release into these two files of the tarball.
TREE_DIFF_OK='include/curl/curlver.h|src/tool_version.h'
pkg_source

# The static link reads the private libraries of each pkg-config file.
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_openssl
dep_zstd
dep_cmake brotli -DBROTLI_DISABLE_TESTS=ON -DBROTLI_BUILD_TOOLS=OFF
dep_ac nghttp2 --enable-lib-only CFLAGS="-O2 -fPIC"
dep_ac nghttp3 --enable-lib-only CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC"
dep_ac ngtcp2 --enable-lib-only --with-openssl CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC"
[ -f "$deps/ngtcp2/lib/libngtcp2_crypto_ossl.a" ] || die "ngtcp2 has no libngtcp2_crypto_ossl.a"
dep_cmake c-ares -DCARES_STATIC=ON -DCARES_SHARED=OFF -DCARES_BUILD_TOOLS=OFF -DCARES_BUILD_TESTS=OFF
dep_ac libssh2 --with-crypto=openssl --with-libz --disable-examples-build --disable-docker-tests \
    CFLAGS="-O2 -fPIC"
dep_ac libunistring CFLAGS="-O2 -fPIC"
dep_ac libidn2 --disable-doc --disable-nls --without-libiconv-prefix CFLAGS="-O2 -fPIC"
dep_ac libpsl --enable-runtime=libidn2 --enable-builtin --disable-man --disable-gtk-doc CFLAGS="-O2 -fPIC"

# curl: each optional library above. The CA certificates: the hashed
# directory /etc/ssl/certs of the host (CURL_CA_BUNDLE, SSL_CERT_FILE,
# SSL_CERT_DIR and --cacert change it). GNU ld writes the map of the link
# to /work/maps/curl.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --with-openssl="$deps/openssl" \
    --with-zlib="$deps/zlib" --with-zstd="$deps/zstd" --with-brotli="$deps/brotli" \
    --with-nghttp2="$deps/nghttp2" --with-nghttp3="$deps/nghttp3" --with-ngtcp2="$deps/ngtcp2" \
    --enable-ares="$deps/c-ares" --with-libssh2="$deps/libssh2" --with-libidn2="$deps/libidn2" \
    --with-libpsl="$deps/libpsl" --without-ca-bundle --with-ca-path=/etc/ssl/certs \
    --enable-ech --enable-httpsrr --enable-ssls-export --disable-ldap --disable-ldaps \
    --without-librtmp --without-libgsasl --disable-docs \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" LIBS="$(pkgconf --static --libs libpsl libidn2)" ||
    ac_fail
make -j"$(nproc)" V=1 curl_LDFLAGS=-all-static
cd /
cp "$tree/src/curl" /work/stage/bin/curl
stage_check
c=/work/stage/bin/curl
$c --version
line=$($c --version | head -n1)
case $line in "curl $PKG_VERSION "*"OpenSSL/4."*) ;; *) die "curl --version gives '$line'" ;; esac
for f in HTTP2 HTTP3 brotli zstd libz IDN PSL AsynchDNS SSL ECH HTTPS-proxy; do
    $c --version | grep -i '^Features:' | grep -qw "$f" || die "curl has no feature $f"
done
for p in scp sftp ws wss; do
    $c --version | grep '^Protocols:' | grep -qw "$p" || die "curl has no protocol $p"
done
$c -sS -o /dev/null file:///etc/os-release || die "curl does not read a file URL"
pack curl /work/stage
linked dep:zlib dep:openssl dep:zstd dep:brotli dep:nghttp2 dep:nghttp3 dep:ngtcp2 dep:c-ares \
    dep:libssh2 dep:libidn2 dep:libunistring dep:libpsl
finish
