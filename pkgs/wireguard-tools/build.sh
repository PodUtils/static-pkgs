#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static wg in the pinned Alpine container (scripts/build.sh
# starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of wireguard-tools and its signature.
# /out/dist:
#   wireguard-tools-RELEASE-linux-ARCH.tar.gz  ./bin/wg, ./bin/wg-quick
#   wireguard-tools-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   wireguard-tools-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# wg: static. wg-quick is the bash script of Linux (src/wg-quick/linux.bash):
# it needs bash, ip of iproute2, and resolvconf or nft for some options.
# GNU ld writes the map of the link to /work/maps/wg.map.
make -C "$tree/src" -j"$(nproc)" wg LDFLAGS="-static -Wl,-Map=/work/maps/"
cp "$tree/src/wg" /work/stage/bin/wg
install -m 0755 "$tree/src/wg-quick/linux.bash" /work/stage/bin/wg-quick
stage_check
line=$(/work/stage/bin/wg --version)
case $line in "wireguard-tools v$PKG_VERSION "*) ;; *) die "wg --version gives '$line'" ;; esac
k=$(/work/stage/bin/wg genkey)
echo "$k" | /work/stage/bin/wg pubkey | grep -Eq '^[A-Za-z0-9+/]{43}=$' || die "wg pubkey gives no key"
head -n1 /work/stage/bin/wg-quick | grep -qx '#!/bin/bash' || die "wg-quick is not the bash script"
pack wireguard-tools /work/stage
linked
finish
