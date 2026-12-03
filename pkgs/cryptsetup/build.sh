#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static cryptsetup in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of cryptsetup and its signature, and the
# source of each [[dep]]. /out/dist:
#   cryptsetup-RELEASE-linux-ARCH.tar.gz  ./bin/cryptsetup, veritysetup, integritysetup
#   cryptsetup-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   cryptsetup-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

progs="cryptsetup veritysetup integritysetup"
# tests/generate-symbols-list of cryptsetup is a bash script (bash of Alpine).
start perl cmake samurai bash
# The release tarball has the translations of po/ again; the commit has
# older copies.
TREE_DIFF_OK='po/.*'
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_openssl
# util-linux: libblkid (the probe of the signatures of a device) and
# libuuid (the UUID of a LUKS header) only; the clock file of libuuid
# is in /var/lib/libuuid.
dep_ac util-linux --localstatedir=/var --runstatedir=/run --disable-all-programs --enable-libblkid --enable-libuuid --disable-nls \
    --disable-bash-completion --disable-asciidoc --without-python --without-systemd --without-udev \
    --without-tinfo --without-ncurses --without-readline CFLAGS="-O2 -fPIC"
for f in libblkid.a libuuid.a; do [ -f "$deps/util-linux/lib/$f" ] || die "no static $f"; done
dep_cmake json-c -DBUILD_STATIC_LIBS=ON -DBUILD_TESTING=OFF -DBUILD_APPS=OFF -DDISABLE_EXTRA_LIBS=ON
# popt reads /etc/popt and /etc/popt.d at run time (POPT_SYSCONFDIR).
dep_ac popt --sysconfdir=/etc --disable-nls CFLAGS="-O2 -fPIC"

# LVM2: libdevmapper only (make device-mapper), the static library
# (static_link), no udev, no SELinux, no systemd.
dep_source lvm2
cd "$dir"
./configure --prefix="$deps/lvm2" --libdir="$deps/lvm2/lib" --enable-static_link --enable-pkgconfig \
    --disable-selinux --disable-udev_sync --disable-readline --disable-blkid_wiping \
    --disable-systemd-journal --disable-sd-notify --without-libaio --without-systemd --without-udev \
    CFLAGS="-O2 -fPIC" || ac_fail
make -j"$(nproc)" device-mapper
make install_device-mapper
cd /
[ -f "$deps/lvm2/lib/libdevmapper.a" ] || die "no static libdevmapper.a"
dep_use lvm2

# cryptsetup: the OpenSSL backend, the internal Argon2 (OpenSSL gives
# Argon2 when it has it), libblkid, the kernel keyring and the OPAL of
# the kernel, LUKS2 reencryption. No external tokens and no ssh token:
# they load a shared library. libtool links each program fully static
# with -all-static; GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-shared --enable-static --disable-nls \
    --disable-asciidoc --disable-ssh-token --disable-external-tokens --disable-selinux --disable-udev \
    --disable-rpath --with-crypto_backend=openssl --enable-year2038 \
    LIBS="$(pkgconf --static --libs devmapper libcrypto blkid uuid json-c popt)" || ac_fail
for d in HAVE_BLKID KERNEL_KEYRING; do
    grep -q "^#define $d 1" config.h || die "configure gives no $d"
done
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make DESTDIR=/work/dst install
cd /
for p in $progs; do
    f=$(find /work/dst -type f -name "$p" | head -n1)
    [ -n "$f" ] || die "no program $p"
    install -m 0755 "$f" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in $progs; do
    line=$("$b/$p" --version 2>&1 | head -n1)
    case $line in "$p $PKG_VERSION"*) say "$line" ;; *) die "$p --version gives '$line'" ;; esac
done
truncate -s 32M /work/luks.img
printf 'pass' > /work/key
"$b/cryptsetup" luksFormat -q --type luks2 --pbkdf pbkdf2 --pbkdf-force-iterations 1000 \
    --key-file /work/key /work/luks.img || die "luksFormat fails"
"$b/cryptsetup" isLuks /work/luks.img || die "isLuks fails"
"$b/cryptsetup" open --test-passphrase --key-file /work/key /work/luks.img || die "the key does not open the header"
pack cryptsetup /work/stage
linked dep:openssl dep:util-linux dep:lvm2 dep:json-c dep:popt
finish
