#!/bin/sh
# The OCI image of a release on ghcr.io (T-003): one FROM scratch image
# for each host, under one index ghcr.io/podutils/static-pkgs:NAME-RELEASE.
# The root of each image holds each archive PART-RELEASE-linux-ARCH.tar.gz
# of the release, unpacked (./bin/..., ./share/..., ./libexec/...).
#
#   sh scripts/image.sh context ASSETS NAME RELEASE CTX
#   sh scripts/image.sh compare ASSETS NAME RELEASE ARCH ROOT
#
# context: write CTX/Dockerfile and CTX/rootfs-ARCH for each host of
# pkgs/NAME/pkg.toml with an image (scripts/pkg.py image-hosts) from the assets in ASSETS (checked by SHA256SUMS).
# compare: ROOT (the files of the image of ARCH) holds the same files with
# the same bytes and modes as the archives of ARCH. Exit 1 on a difference.
set -eu
die() { echo "image: $*" >&2; exit 1; }
[ "$#" -ge 5 ] || die "usage: image.sh context|compare ASSETS NAME RELEASE ..."
cmd=$1 assets=$2 name=$3 release=$4
root=$(cd "$(dirname "$0")/.." && pwd)
pkgdir=$root/pkgs/$name
tag=$(python3 -I "$root/scripts/pkg.py" release "$pkgdir" "$release")
(cd "$assets" && sha256sum -c --quiet SHA256SUMS) || die "$assets does not match SHA256SUMS"

# Unpack each archive of ARCH into DIR. Two archives must not give the same
# file.
unpack() {
    n=0
    for a in "$assets"/*-"$release"-linux-"$1".tar.gz; do
        [ -f "$a" ] || continue
        for m in $(tar -tzf "$a" | grep -v '/$'); do
            [ ! -e "$2/$m" ] || die "two archives give $m"
        done
        tar -xzf "$a" -C "$2" --no-same-owner
        n=$((n + 1))
    done
    [ "$n" -gt 0 ] || die "no archive *-$release-linux-$1.tar.gz in $assets"
}

case $cmd in
    context)
        [ "$#" -eq 5 ] || die "usage: image.sh context ASSETS NAME RELEASE CTX"
        ctx=$5
        mkdir -p "$ctx"
        [ -z "$(find "$ctx" -mindepth 1 -maxdepth 1)" ] || die "$ctx is not empty"
        # rootfs-TARGETARCHTARGETVARIANT: the platform with no linux/ and no
        # / (linux/arm/v7 gives armv7, linux/386 gives 386).
        # Each host with an image: not a Windows pseudo-host (T-033).
        for h in $(python3 -I "$root/scripts/pkg.py" image-hosts "$pkgdir"); do
            r=rootfs-$(python3 -I "$root/scripts/pkg.py" host "$h" platform | sed -e 's|^linux/||' -e 's|/||g')
            mkdir "$ctx/$r"
            unpack "$h" "$ctx/$r"
            echo "$r ($h): $(find "$ctx/$r" -type f | wc -l) files"
        done
        # No RUN: buildx makes the image of each host with no emulation.
        cat > "$ctx/Dockerfile" <<EOF
FROM scratch
ARG TARGETARCH
ARG TARGETVARIANT
COPY rootfs-\${TARGETARCH}\${TARGETVARIANT}/ /
ENV PATH=/bin
LABEL org.opencontainers.image.title="$tag"
EOF
        ;;
    compare)
        [ "$#" -eq 6 ] || die "usage: image.sh compare ASSETS NAME RELEASE ARCH ROOT"
        arch=$5 got=$6
        want=$(mktemp -d)
        unpack "$arch" "$want"
        # Each regular file with its SHA-256, then each executable file.
        list() { (cd "$1" && find . -type f -exec sha256sum {} + | sort -k 2 && find . -type f -perm -u+x | sort); }
        list "$want" > "$want.list"
        list "$got" > "$want.got"
        if ! diff "$want.list" "$want.got"; then
            rm -rf "$want" "$want.list" "$want.got"
            die "the image of $arch is not the archives of $arch (above: < archives, > image)"
        fi
        echo "the image of $arch holds the $(find "$want" -type f | wc -l) files of the archives of $arch, byte for byte"
        rm -rf "$want" "$want.list" "$want.got"
        ;;
    *) die "no command $cmd" ;;
esac
