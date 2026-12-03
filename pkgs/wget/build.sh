#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU Wget in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of wget and of each [[dep]]. /out/dist:
#   wget-RELEASE-linux-ARCH.tar.gz  ./bin/wget
#   wget-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   wget-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl cmake samurai
# The release of wget writes ChangeLog of the tarball from the log of git.
TREE_DIFF_OK='ChangeLog'
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_openssl
dep_pcre2
dep_cmake c-ares -DCARES_STATIC=ON -DCARES_SHARED=OFF -DCARES_BUILD_TOOLS=OFF -DCARES_BUILD_TESTS=OFF
dep_ac libunistring CFLAGS="-O2 -fPIC"
dep_ac libidn2 --disable-doc --disable-nls --without-libiconv-prefix CFLAGS="-O2 -fPIC"
dep_ac libpsl --enable-runtime=libidn2 --enable-builtin --disable-man --disable-gtk-doc CFLAGS="-O2 -fPIC"

# wget: TLS of OpenSSL, the CA certificates of /etc/ssl (OPENSSLDIR: the
# file cert.pem and the hashed directory certs), zlib, PCRE2, c-ares, IDN
# of libidn2 and the Public Suffix List of libpsl; no NLS, no Metalink, no
# GPGME. configure reads the static libraries of each library from
# pkg-config (PKG_CONFIG of pkgconf --static). OpenSSL 4 has no SSLv3
# method and no engines: OPENSSL_NO_SSL3_METHOD and OPENSSL_NO_ENGINE tell
# src/openssl.c so. GNU ld writes the map of the link to
# /work/maps/wget.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --with-ssl=openssl --with-zlib --with-cares \
    --enable-pcre2 --with-libidn --with-libpsl --without-metalink --without-gpgme --disable-nls \
    --disable-rpath CPPFLAGS="$CPPFLAGS -DOPENSSL_NO_SSL3_METHOD -DOPENSSL_NO_ENGINE" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/wget" /work/stage/bin/wget
stage_check
b=/work/stage/bin
$b/wget --version | head -n 8
line=$($b/wget --version | head -n1)
case $line in "GNU Wget $PKG_VERSION "*) ;; *) die "wget --version gives '$line'" ;; esac
for f in +https +ssl/openssl +psl +iri +cares -lpcre2-8 -lz; do
    $b/wget --version | grep -q -- "$f" || die "wget has no $f"
done
pack wget /work/stage
linked dep:zlib dep:openssl dep:pcre2 dep:c-ares dep:libunistring dep:libidn2 dep:libpsl
finish
