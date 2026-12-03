#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static sudo in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of sudo and of each [[dep]]. /out/dist:
#   sudo-RELEASE-linux-ARCH.tar.gz  ./bin/sudo, ./bin/visudo, ./bin/sudoreplay, ./bin/cvtsudoers, ./bin/sudo_logsrvd, ./bin/sudo_sendlog, ./bin/sudoedit
#   sudo-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   sudo-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start perl
pkg_source
apply_patches
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_openssl

# sudo: no shared library (the sudoers policy, the group plugin and
# libsudo_util are in the programs), shadow passwords (crypt of musl; no
# PAM: a static program cannot load a PAM module), the log server and its
# client with TLS (OpenSSL), compressed I/O logs (zlib), the insults, no
# intercept and no noexec (each is a shared object for LD_PRELOAD), no
# PIE, no NLS. The patch reads an ASN1_STRING of OpenSSL 4 by its
# functions. libtool links with -all-static; GNU ld writes the map of
# each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --sbindir=/usr/bin --libexecdir=/usr/libexec --sysconfdir=/etc \
    --with-rundir=/run/sudo --with-vardir=/var/db/sudo --disable-shared --enable-static-sudoers \
    --disable-shared-libutil --without-pam --enable-openssl --enable-zlib="$deps/zlib" \
    --disable-intercept --with-noexec=no --disable-pie --disable-nls --with-env-editor \
    --with-all-insults --with-secure-path --without-sendmail || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make install DESTDIR=/work/inst INSTALL_OWNER= LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
ls -l /work/inst/usr/bin
cd /
cp "/work/inst/usr/bin/sudo" /work/stage/bin/sudo
cp "/work/inst/usr/bin/visudo" /work/stage/bin/visudo
cp "/work/inst/usr/bin/sudoreplay" /work/stage/bin/sudoreplay
cp "/work/inst/usr/bin/cvtsudoers" /work/stage/bin/cvtsudoers
cp "/work/inst/usr/bin/sudo_logsrvd" /work/stage/bin/sudo_logsrvd
cp "/work/inst/usr/bin/sudo_sendlog" /work/stage/bin/sudo_sendlog
ln -s sudo /work/stage/bin/sudoedit
stage_check
b=/work/stage/bin
uv=${PKG_VERSION%.*}p${PKG_VERSION##*.}
line=$($b/sudo -V | head -n1)
[ "$line" = "Sudo version $uv" ] || die "sudo -V gives '$line'"
printf 'root ALL=(ALL:ALL) ALL\n' > /work/sudoers
$b/visudo -c -f /work/sudoers || die "visudo -c fails"
pack sudo /work/stage
linked dep:zlib dep:openssl
finish
