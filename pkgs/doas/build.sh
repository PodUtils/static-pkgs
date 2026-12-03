#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static OpenDoas in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of doas and of each [[dep]]. /out/dist:
#   doas-RELEASE-linux-ARCH.tar.gz  ./bin/doas
#   doas-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   doas-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start bison
pkg_source
apply_patches

# doas: shadow passwords (crypt of musl; no PAM: a static program cannot
# load a PAM module), the persist option (timestamps), the parser of
# bison. The patch adds --version. GNU ld writes the map of the link to
# /work/maps/doas.map.
cd "$tree"
LDFLAGS="$LDFLAGS -Wl,-Map=/work/maps/" ./configure --prefix=/usr --sysconfdir=/etc --enable-static \
    --without-pam --with-shadow --with-timestamp || ac_fail
make -j"$(nproc)" YACC="bison -y" LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/"
cd /
cp "$tree/doas" /work/stage/bin/doas
stage_check
b=/work/stage/bin
line=$($b/doas --version | head -n1)
[ "$line" = "doas (OpenDoas) $PKG_VERSION" ] || die "doas --version gives '$line'"
echo 'permit nopass root' > /work/doas.conf
$b/doas -C /work/doas.conf || die "doas -C does not accept a valid file"
pack doas /work/stage
linked
finish
