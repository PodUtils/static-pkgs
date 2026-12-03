#!/bin/sh
# Check the assets of a build of bubblewrap on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/bubblewrap/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/bwrap, a static ELF that reports the version of pkg.toml. bwrap
# runs a sandbox when the host allows user namespaces for this user and
# runs bwrap natively (not under qemu-user); else the check tells so and
# skips this step. bwrap reports its version
# in an empty container (scratch) with no network; with no docker
# command, the check tells so and skips this step. Each file of the
# static link with a copyleft licence has its source asset in
# DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
work=$(mktemp -d)
image=static-pkgs-check-bwrap-$$
trap 'rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/bwrap-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/bwrap" ] || die "$a holds $members, not ./bin/bwrap"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
bwrap=$work/root/bin/bwrap
sh "$CHECK_STATIC" "$bwrap"
line=$("$bwrap" --version)
[ "$line" = "bubblewrap $version" ] || die "bwrap reports '$line', not bubblewrap $version"
echo "check: bwrap: $line"

# A sandbox with a new user, mount, PID, network, IPC and UTS namespace,
# an empty root (tmpfs) and the bin/ of the archive: bwrap runs in it. A
# host that refuses user namespaces gives "Operation not permitted" or
# "Permission denied".
# On a foreign host the static qemu-user of the runner runs bwrap, and
# qemu-user creates no namespaces: skip the sandbox there.
emulate=$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)
rc=0
[ -z "$emulate" ] || rc=emulated
[ "$rc" = emulated ] || "$bwrap" --unshare-all --ro-bind "$work/root/bin" /bin --proc /proc --dev /dev \
    /bin/bwrap --version > "$work/sandbox.out" 2> "$work/sandbox.err" || rc=$?
if [ "$rc" = emulated ]; then
    echo "check: qemu-$emulate runs bwrap on this runner: skip the sandbox"
elif [ "$rc" = 0 ]; then
    [ "$(cat "$work/sandbox.out")" = "bubblewrap $version" ] || die "bwrap in a sandbox gives '$(cat "$work/sandbox.out")'"
    echo "check: bwrap runs bwrap in a sandbox of new namespaces"
elif grep -Eq 'Operation not permitted|Permission denied|No permissions to create' "$work/sandbox.err"; then
    echo "check: the host refuses user namespaces: skip the sandbox ($(head -1 "$work/sandbox.err"))"
else
    cat "$work/sandbox.err" >&2
    die "bwrap fails a sandbox with exit $rc"
fi

if command -v docker > /dev/null 2>&1; then
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/bwrap --version)
    [ "$line" = "bubblewrap $version" ] || die "bwrap in a scratch container reports '$line'"
    echo "check: bwrap in a scratch container: $line"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/bubblewrap-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: bubblewrap $release linux-$arch: the assets pass"
