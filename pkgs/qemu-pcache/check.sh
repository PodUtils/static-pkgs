#!/bin/sh
# Check the assets of a test build of qemu-pcache on the host that built
# them (amd64).
#
#   CHECK_STATIC=PATH sh pkgs/qemu-pcache/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates. For each
# user-mode emulator of pkg.toml and qemu-img: the one member ./bin/NAME,
# a static ELF, the version of pkg.toml in --version. Then the smoke tests
# of pkgs/qemu, each with QEMU_PCACHE unset, with an empty cache, with the
# warm cache, and with QEMU_PCACHE_VERIFY=1 (translate again and compare):
#   qemu-x86_64 runs the static qemu-img of this build (create, info,
#   convert, check of a qcow2 image);
#   qemu-aarch64 runs the static qemu-img of the arm64 host of the release
#   qemu-11.1.3.1 (pinned by its SHA-256), with the same work.
# Each run must give the same output, and the cache must hold files after
# the first run with it. Then scripts/pkg.py linked.
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
pkg() { python3 -I "$here/../../scripts/pkg.py" "$@"; }
version=$(pkg get "$here" version)
version_re=$(echo "$version" | sed 's/\./\\./g')
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
die() { echo "check: $*" >&2; exit 1; }
[ "$arch" = amd64 ] || die "the cache is for an x86_64 host; no check for $arch"

# The guest program of qemu-aarch64: qemu-img of qemu-11.1.3.1, linux-arm64.
GUEST_URL=https://github.com/PodUtils/static-pkgs/releases/download/qemu-11.1.3.1/qemu-img-11.1.3.1-linux-arm64.tar.gz
GUEST_SHA256=88c6ea18d9c2dca5dcd898c7339fd8968c1b470ef57663b846d26ee56983950e

names=$(pkg get "$here" targets | sed -n 's/^\(.*\)-linux-user$/qemu-\1/p')
[ "$(echo "$names" | wc -l)" = "$(pkg get "$here" targets | wc -l)" ] ||
    die "a target of pkg.toml is not NAME-linux-user"
for name in $names qemu-img; do
    a=$dist/$name-$release-linux-$arch.tar.gz
    [ -f "$a" ] || die "no asset $a"
    members=$(tar -tzf "$a" | grep -v '/$')
    [ "$members" = "./bin/$name" ] || die "$a holds $members, not ./bin/$name"
    tar -xzf "$a" -C "$work"
    sh "$CHECK_STATIC" "$work/bin/$name"
    line=$("$work/bin/$name" --version | head -1)
    echo "$line" | grep -Eq "version $version_re([^0-9.]|\$)" || die "$name reports '$line', not $version"
    echo "check: $name: $line"
done

mkdir "$work/guest"
curl -qfsSL --retry 5 --max-time 300 -o "$work/guest.tar.gz" "$GUEST_URL"
echo "$GUEST_SHA256  $work/guest.tar.gz" | sha256sum -c - > /dev/null || die "$GUEST_URL has another SHA-256"
tar -xzf "$work/guest.tar.gz" -C "$work/guest"

# Run qemu-img (the program IMG) under the emulator EMU in a new directory:
# the output goes to stdout, with the paths of the directory removed.
work_of() {
    d=$(mktemp -d "$work/run.XXXXXX")
    (
        cd "$d"
        "$1" "$2" create -q -f qcow2 a.qcow2 64M
        "$1" "$2" info a.qcow2 | grep -v '^disk size:'
        "$1" "$2" convert -O raw a.qcow2 a.raw
        "$1" "$2" convert -c -O qcow2 a.raw b.qcow2
        "$1" "$2" check b.qcow2
        sha256sum a.raw
    )
    rm -rf "$d"
}

# EMU and IMG with QEMU_PCACHE unset, then with an empty cache, the warm
# cache, and the verify mode; each output must be the same.
smoke() {
    emu=$1 img=$2
    unset QEMU_PCACHE QEMU_PCACHE_VERIFY
    work_of "$emu" "$img" > "$work/stock.out" || die "$(basename "$emu") with no cache fails"
    cache=$work/cache-$(basename "$emu")
    mkdir "$cache"
    QEMU_PCACHE=$cache work_of "$emu" "$img" > "$work/cold.out" || die "$(basename "$emu") with an empty cache fails"
    n=$(find "$cache" -type f | wc -l)
    [ "$n" -gt 0 ] || die "$(basename "$emu") wrote no file into the cache"
    size=$(du -sk "$cache" | cut -f 1)
    QEMU_PCACHE=$cache work_of "$emu" "$img" > "$work/warm.out" || die "$(basename "$emu") with the warm cache fails"
    QEMU_PCACHE=$cache QEMU_PCACHE_VERIFY=1 work_of "$emu" "$img" > "$work/verify.out" 2> "$work/verify.err" ||
        { cat "$work/verify.err" >&2; die "$(basename "$emu") fails in the verify mode"; }
    for m in cold warm verify; do
        cmp -s "$work/stock.out" "$work/$m.out" || { diff "$work/stock.out" "$work/$m.out" >&2 || true; die "$(basename "$emu"): the output of the $m run is not the output with no cache"; }
    done
    echo "check: $(basename "$emu") runs qemu-img with no cache, an empty cache, the warm cache and the verify mode: the same output; the cache holds $n files ($size KiB)"
}
smoke "$work/bin/qemu-x86_64" "$work/bin/qemu-img"
smoke "$work/bin/qemu-aarch64" "$work/guest/bin/qemu-img"

pkg linked "$here" "$dist/qemu-pcache-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: qemu-pcache $release linux-$arch: the assets pass"
