#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static swtpm in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of swtpm and of each [[dep]]. /out/dist:
#   swtpm-RELEASE-linux-ARCH.tar.gz  ./bin/swtpm, ./bin/swtpm_setup, ./bin/swtpm_ioctl, ./bin/swtpm_bios
#   swtpm-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   swtpm-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start musl-libintl perl meson python3 py3-packaging autoconf automake libtool bash gawk expect socat
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
# GMP: only for swtpm_localca, which the build makes but the archive does
# not hold (it needs swtpm_cert of GnuTLS).
dep_gmp
dep_openssl
dep_pcre2
dep_ac libffi --disable-docs CFLAGS="-O2 -fPIC"
# glib and json-glib: meson, static libraries only, no download of a
# subproject (the libintl of musl: libc and the header of musl-libintl),
# no introspection, no documentation,
# no tests, no NLS.
for m in glib json-glib; do
    dep_source "$m"
    set -- -Dintrospection=disabled -Dtests=false -Dnls=disabled
    [ "$m" = json-glib ] || set -- "$@" -Ddocumentation=false -Dselinux=disabled -Dlibmount=disabled -Dsysprof=disabled \
        -Dman-pages=disabled -Dlibelf=disabled -Dxattr=false
    [ "$m" = glib ] || set -- "$@" -Ddocumentation=disabled -Dgtk_doc=disabled -Dman=false \
        -Dconformance=false
    meson setup "/work/build-$m" "$dir" --prefix="$deps/$m" --libdir=lib --buildtype=release \
        --default-library=static --prefer-static --wrap-mode=nodownload -Dc_args="-O2 -fPIC $CPPFLAGS" "$@"
    ninja -C "/work/build-$m" install
    dep_use "$m"
done
dep_ac libtasn1 --disable-doc CFLAGS="-O2 -fPIC"
# libtpms: TPM 1.2 and TPM 2.0 with the libcrypto of OpenSSL; its GitHub
# archive has no configure.
dep_source libtpms
cd "$dir"
NOCONFIGURE=1 ./autogen.sh
./configure --prefix="$deps/libtpms" --libdir="$deps/libtpms/lib" --disable-shared --enable-static \
    --with-openssl --with-tpm2 CFLAGS="-O2 -fPIC" || ac_fail
make -j"$(nproc)"
make install
dep_use libtpms
cd /

# swtpm: the TPM emulator with libtpms (TPM 1.2 and TPM 2.0), the socket
# and character device interfaces, swtpm_setup (glib, json-glib), OpenSSL,
# no GnuTLS (swtpm_cert and swtpm_localca need it: swtpm_setup makes no
# EK certificate), no CUSE (libfuse), no seccomp, no SELinux. libtool
# links with -all-static; GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
NOCONFIGURE=1 ./autogen.sh
./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --disable-shared --enable-static \
    --with-openssl --without-gnutls --without-cuse --without-seccomp --without-selinux --disable-tests \
    --disable-hardening LIBS="$(pkgconf --static --libs libtpms json-glib-1.0 glib-2.0 libtasn1 openssl)" ||
    ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make install DESTDIR=/work/inst LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
ls -l /work/inst/usr/bin
cd /
cp "/work/inst/usr/bin/swtpm" /work/stage/bin/swtpm
cp "/work/inst/usr/bin/swtpm_setup" /work/stage/bin/swtpm_setup
cp "/work/inst/usr/bin/swtpm_ioctl" /work/stage/bin/swtpm_ioctl
cp "/work/inst/usr/bin/swtpm_bios" /work/stage/bin/swtpm_bios
stage_check
b=/work/stage/bin
line=$($b/swtpm --version | head -n1)
case $line in *"version $PKG_VERSION"*) ;; *) die "swtpm --version gives '$line'" ;; esac
pack swtpm /work/stage
linked dep:openssl dep:glib dep:json-glib dep:libtpms
finish
