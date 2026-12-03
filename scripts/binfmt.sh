#!/bin/sh
# Register the static qemu-user of the release qemu-11.1.3.1 for one
# target in binfmt_misc of the runner (amd64), with the flag F: the kernel
# opens the emulator once, so a container of another architecture runs it
# with no file of the host. The build of a foreign host (scripts/pkg.py
# host HOST emulate) then runs natively in its container.
#
#   sh scripts/binfmt.sh TARGET
#
# TARGET: arm, riscv64, loongarch64, ppc64le or s390x. Needs sudo. The
# magic and the mask come from scripts/qemu-binfmt-conf.sh of QEMU 11.1.3.
set -eu
[ "$#" -eq 1 ] || { echo "usage: binfmt.sh TARGET" >&2; exit 2; }
t=$1
die() { echo "binfmt: $*" >&2; exit 1; }
base=https://github.com/PodUtils/static-pkgs/releases/download/qemu-11.1.3.1
case $t in
    arm)
        sum=22dd16627cd363ea3fafcd762de2848b9784963fd63941865f6090c09a8b9eb0
        magic='\x7fELF\x01\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x28\x00'
        mask='\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff' ;;
    riscv64)
        sum=688b15b3511c0def11810cc253ac3fb6062ee0a762672cc9123df68fc767509d
        magic='\x7fELF\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\xf3\x00'
        mask='\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff' ;;
    loongarch64)
        sum=4b71424941b6a36cda2e088705713383670ad5dfe22c9ec8bed01fc025b1c969
        magic='\x7fELF\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x02\x01'
        mask='\xff\xff\xff\xff\xff\xff\xff\xfc\x00\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff' ;;
    ppc64le)
        sum=386ff3df21c29f945ae212141f150d018f70dfadafffff0ac70a100746de25ab
        magic='\x7fELF\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x15\x00'
        mask='\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\x00' ;;
    s390x)
        sum=8676d8c0eeb245bcb5bc9d550c66b3183d5bb8951ca1c112bc94d1a400dde9f7
        magic='\x7fELF\x02\x02\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x16'
        mask='\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff' ;;
    *) die "no target $t" ;;
esac
[ "$(uname -m)" = x86_64 ] || die "the runner is $(uname -m), not x86_64"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
asset=qemu-$t-11.1.3.1-linux-amd64.tar.gz
curl -qfsSL --retry 5 --max-time 300 -o "$work/$asset" "$base/$asset"
(cd "$work" && echo "$sum  $asset" | sha256sum -c - > /dev/null) || die "$asset has another SHA-256 than $sum"
tar -xzf "$work/$asset" -C "$work" "./bin/qemu-$t"
emu=/usr/local/bin/qemu-$t-static-pkgs
sudo install -m 0755 "$work/bin/qemu-$t" "$emu"
[ -e /proc/sys/fs/binfmt_misc/register ] || sudo mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc
name=static-pkgs-qemu-$t
if [ -e "/proc/sys/fs/binfmt_misc/$name" ]; then
    echo -1 | sudo tee "/proc/sys/fs/binfmt_misc/$name" > /dev/null
fi
# binfmt_misc reads the \x escapes of magic and mask itself. The newest
# entry comes first, so it takes the place of an older one for the target.
printf ':%s:M::%s:%s:%s:F' "$name" "$magic" "$mask" "$emu" | sudo tee /proc/sys/fs/binfmt_misc/register > /dev/null
grep -q '^enabled$' "/proc/sys/fs/binfmt_misc/$name" || die "$name is not enabled"
grep -q '^flags: F$' "/proc/sys/fs/binfmt_misc/$name" || die "$name has not the flag F"
echo "binfmt: $name runs $emu ($("$emu" --version | head -1))"
