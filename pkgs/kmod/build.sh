#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static kmod in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of kmod and of each [[dep]]. /out/dist:
#   kmod-RELEASE-linux-ARCH.tar.gz  ./bin/kmod, ./bin/depmod, ./bin/insmod, ./bin/lsmod, ./bin/modinfo, ./bin/modprobe, ./bin/rmmod
#   kmod-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   kmod-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl meson samurai scdoc
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_xz
dep_zstd
dep_openssl

# kmod: one program (the links depmod, insmod, lsmod, modinfo, modprobe
# and rmmod run it), libkmod in it, the modules of zstd, xz and gzip, and
# the signatures of modules (OpenSSL); no dlopen of a library. The modules
# of /lib/modules, the configuration of /etc/modprobe.d. GNU ld writes the
# map of the link to /work/maps/kmod.map.
PKG_CONFIG=pkgconf meson setup /work/build "$tree" --prefix=/usr --buildtype=release --default-library=static \
    --prefer-static -Dzstd=enabled -Dxz=enabled -Dzlib=enabled -Dopenssl=enabled -Ddlopen= \
    -Dtools=true -Dmanpages=false -Ddocs=false -Dbuild-tests=false \
    -Dc_link_args="-static -Wl,-Map=/work/maps/"
ninja -C /work/build
cd /
cp "/work/build/kmod" /work/stage/bin/kmod
ln -s kmod /work/stage/bin/depmod
ln -s kmod /work/stage/bin/insmod
ln -s kmod /work/stage/bin/lsmod
ln -s kmod /work/stage/bin/modinfo
ln -s kmod /work/stage/bin/modprobe
ln -s kmod /work/stage/bin/rmmod
stage_check
b=/work/stage/bin
$b/kmod --version
line=$($b/kmod --version | head -n1)
[ "$line" = "kmod version $PKG_VERSION" ] || die "kmod --version gives '$line'"
for f in +ZSTD +XZ +ZLIB +OPENSSL; do
    $b/kmod --version | grep -q -- "$f" || die "kmod has no $f"
done
pack kmod /work/stage
linked dep:zlib dep:xz dep:zstd dep:openssl
finish
