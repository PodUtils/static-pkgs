#!/bin/sh
# Check the assets of a test build of qemu-pcid on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/qemu-pcid/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates. For
# qemu-system-x86_64 and qemu-img: the one member ./bin/NAME, a static ELF,
# the version of pkg.toml in --version. The firmware of the data archive.
# KVM in -accel help (amd64 only).
# The CPU model max under TCG has the feature pcid (QMP
# query-cpu-model-expansion); the qemu-system-x86_64 of the release
# qemu-11.1.3.1 (pinned by its SHA-256) does not. The boots of pkgs/qemu
# with -smp 4: each runs until the time limit. Then scripts/pkg.py linked.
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

# The control: the qemu-system-x86_64 of qemu-11.1.3.1, with no patch.
case $arch in
    amd64) STOCK_SHA256=041d603c42f1b0de859393f017f9a15d6482060e3c0223af8e37172103b9293e ;;
    arm64) STOCK_SHA256=d8df8b50c4c0d009c486f668cda94b42a39a577bc5b16d08efadaf6610e64d6c ;;
    *) die "no host $arch" ;;
esac
STOCK_URL=https://github.com/PodUtils/static-pkgs/releases/download/qemu-11.1.3.1/qemu-system-x86_64-11.1.3.1-linux-$arch.tar.gz

for name in qemu-system-x86_64 qemu-img; do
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
data=$dist/qemu-data-$release-linux-$arch.tar.gz
[ -f "$data" ] || die "no asset $data"
tar -xzf "$data" -C "$work"
for f in bios-256k.bin qboot.rom kvmvapic.bin; do
    [ -s "$work/share/qemu/$f" ] || die "$data has no share/qemu/$f"
done
qemu=$work/bin/qemu-system-x86_64
# KVM runs an x86_64 guest on an x86_64 host only.
if [ "$arch" = amd64 ]; then
    "$qemu" -accel help | grep -qx kvm || die "qemu-system-x86_64 does not advertise kvm"
fi

# The value of the feature pcid of the CPU model max under TCG: true,
# false, or none.
pcid() {
    printf '%s\n' '{"execute":"qmp_capabilities"}' \
        '{"execute":"query-cpu-model-expansion","arguments":{"type":"full","model":{"name":"max"}}}' \
        '{"execute":"quit"}' |
        timeout 60 "$1" -machine none -accel tcg -nodefaults -display none -qmp stdio 2> /dev/null |
        python3 -I -c '
import json, sys
for line in sys.stdin:
    try:
        m = json.loads(line)
    except ValueError:
        continue
    r = m.get("return")
    if isinstance(r, dict) and "model" in r:
        v = r["model"].get("props", {}).get("pcid")
        print("none" if v is None else str(v).lower())
        sys.exit(0)
print("none")'
}
got=$(pcid "$qemu")
[ "$got" = true ] || die "the CPU model max under TCG has pcid=$got, not true"
mkdir "$work/stock"
curl -qfsSL --retry 5 --max-time 300 -o "$work/stock.tar.gz" "$STOCK_URL"
echo "$STOCK_SHA256  $work/stock.tar.gz" | sha256sum -c - > /dev/null || die "$STOCK_URL has another SHA-256"
tar -xzf "$work/stock.tar.gz" -C "$work/stock"
stock=$(pcid "$work/stock/bin/qemu-system-x86_64")
[ "$stock" != true ] || die "the qemu-system-x86_64 of qemu-11.1.3.1 also has pcid: the check proves nothing"
echo "check: the CPU model max under TCG has pcid=true (qemu-11.1.3.1: pcid=$stock)"

# Run until the time limit: exit 124 is the pass.
boots() {
    rc=0
    timeout 10 "$qemu" "$@" -display none -nodefaults -serial none -monitor none -m 1G -smp 4 \
        -accel tcg > "$work/boot.log" 2>&1 || rc=$?
    [ "$rc" = 124 ] || { cat "$work/boot.log" >&2; die "qemu-system-x86_64 $* stopped with exit $rc before the time limit"; }
    echo "check: qemu-system-x86_64 $* -smp 4 runs until the time limit"
}
boots -machine q35
boots -machine q35 -bios qboot.rom
boots -machine q35 -cpu max
boots -machine q35 -cpu max,svm=on -bios qboot.rom
pkg linked "$here" "$dist/qemu-pcid-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: qemu-pcid $release linux-$arch: the assets pass"
