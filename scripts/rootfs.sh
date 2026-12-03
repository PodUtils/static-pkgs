#!/bin/sh
# The build image of a host that the pinned Alpine image of pkg.toml does
# not have (loongarch64): the minirootfs of the same Alpine release,
# pinned by its SHA-256 and checked by the signature of Alpine
# (keys/0482D84022F52DF1C4E7CD43293ACD0907D9495A.asc, Natanael Copa, the
# key of https://alpinelinux.org/downloads/), imported as a local image.
#
#   sh scripts/rootfs.sh image ARCH
#
# Writes the name of the image for ARCH, or nothing when the image of
# pkg.toml has ARCH. The import runs once: a later call finds the image.
set -eu
die() { echo "rootfs: $*" >&2; exit 1; }
if [ "$#" -ne 2 ] || [ "$1" != image ]; then die "usage: rootfs.sh image ARCH"; fi
arch=$2
here=$(cd "$(dirname "$0")" && pwd)
signer=0482D84022F52DF1C4E7CD43293ACD0907D9495A
case $arch in
    loongarch64)
        version=3.24.4
        sum=19b35a5f16364e553fea080c8829e8ee7f39d5082bae90a923138af2bac33626
        platform=linux/loong64
        ;;
    *) exit 0 ;;
esac
image=static-pkgs-rootfs:alpine-$version-$arch
if docker image inspect "$image" > /dev/null 2>&1; then
    echo "$image"
    exit 0
fi
name=alpine-minirootfs-$version-$arch.tar.gz
url=https://dl-cdn.alpinelinux.org/alpine/v${version%.*}/releases/$arch/$name
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
n=1
until curl -qfsSL --max-time 300 -o "$work/$name" "$url" && curl -qfsSL --max-time 60 -o "$work/$name.asc" "$url.asc"; do
    [ "$n" -lt 5 ] || die "failed 5 times: $url"
    sleep $((n * 10))
    n=$((n + 1))
done
(cd "$work" && echo "$sum  $name" | sha256sum -c - > /dev/null) || die "$name has another SHA-256 than $sum"
gpg --dearmor < "$here/keys/$signer.asc" > "$work/signer.gpg"
gpgv --status-fd 1 --keyring "$work/signer.gpg" "$work/$name.asc" "$work/$name" > "$work/status" 2> /dev/null ||
    die "the signature of $name does not verify"
grep -q "VALIDSIG.* $signer\$\|VALIDSIG $signer " "$work/status" || die "the signature of $name is not by $signer"
docker import --platform "$platform" "$work/$name" "$image" > /dev/null
echo "rootfs: $name (SHA-256 $sum, signed by $signer) is $image" >&2
echo "$image"
