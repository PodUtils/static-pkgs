#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of libnbd on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/libnbd/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/nbdinfo, nbdcopy, nbddump and nbdfuse, static
# ELF files that report the version of pkg.toml and of their libnbd.
# nbdserve.py (python3) serves a file on a Unix socket with the NBD
# protocol. nbdinfo, nbdcopy and nbddump read the export by an NBD URI
# (libxml2), and nbdcopy writes it. Where /dev/fuse exists and the check
# runs as root (or sudo -n works), nbdfuse mounts the export and the
# check compares the bytes. nbdinfo reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = --interop ]; then shift; exec sh "$here/interop.sh" "$@"; fi
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="nbdinfo nbdcopy nbddump nbdfuse"
ck_members libnbd ./bin/nbdinfo ./bin/nbdcopy ./bin/nbddump ./bin/nbdfuse
ck_static
b=$root/bin
for p in $progs; do
    ck_line "$p $version" "$b/$p" --version
    "$b/$p" --version 2>&1 | sed -n 2p | grep -qx "libnbd $version" || die "$p does not report libnbd $version"
done
grep -q '/libfuse3\.a	dep:libfuse	3\.' "$dist/$name-$release-linux-$arch.linked.txt" || die "the link has no libfuse 3"
grep -q '/libxml2\.a	dep:libxml2	2\.' "$dist/$name-$release-linux-$arch.linked.txt" || die "the link has no libxml2"

# The NBD server: a file of 4 MiB (a known head, then random bytes).
command -v python3 > /dev/null 2>&1 || die "no python3 for nbdserve.py"
f=$work/served.img
{ printf 'static-pkgs nbd\n'; head -c 4194288 /dev/urandom; } > "$work/a.img"
cp "$work/a.img" "$f"
sock=$work/nbd.sock
python3 -I "$here/nbdserve.py" "$sock" "$f" &
srv=$!
trap 'kill "$srv" 2> /dev/null || true; rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
n=0
until [ -S "$sock" ]; do
    n=$((n + 1))
    [ "$n" -le 100 ] || die "nbdserve.py makes no socket $sock"
    sleep 0.1
done
uri="nbd+unix:///?socket=$sock"
size=$("$b/nbdinfo" --size "$uri") || die "nbdinfo --size $uri fails"
[ "$size" = 4194304 ] || die "nbdinfo --size gives '$size', not 4194304"
"$b/nbdinfo" "$uri" > "$work/info.txt" || die "nbdinfo $uri fails"
grep -q 'export-size: 4194304' "$work/info.txt" || die "nbdinfo gives no export-size 4194304"
echo "check: nbdinfo: the export has 4194304 bytes"
"$b/nbdcopy" "$uri" "$work/out.img" || die "nbdcopy from the export fails"
cmp "$work/a.img" "$work/out.img" || die "nbdcopy gives other bytes than the export"
head -c 4194304 /dev/urandom > "$work/b.img"
"$b/nbdcopy" "$work/b.img" "$uri" || die "nbdcopy to the export fails"
cmp "$work/b.img" "$f" || die "the export has other bytes than the file that nbdcopy wrote"
echo "check: nbdcopy: a copy from and a copy to the export give the same bytes"
cp "$work/a.img" "$f"
"$b/nbddump" --length 16 "$uri" > "$work/dump.txt" || die "nbddump fails"
grep -q '|static-pkgs nbd' "$work/dump.txt" || die "nbddump gives '$(head -n1 "$work/dump.txt")'"
echo "check: nbddump: $(head -n1 "$work/dump.txt")"

# nbdfuse: a mount needs /dev/fuse and root (or fusermount3). A bound
# of 60 s (timeout) stops each step; a timeout is a fault. The trap
# kills nbdfuse and unmounts before it removes the work directory.
mp=$work/mnt
fuse_stop() {
    if [ -s "$work/nbdfuse.pid" ]; then
        ck_root kill -KILL "$(cat "$work/nbdfuse.pid")" 2> /dev/null || true
    fi
    ck_root umount -l "$mp" 2> /dev/null || true
    return 0
}
foreign=$(ck_fuse_foreign "$b/nbdfuse")
if [ ! -c /dev/fuse ]; then
    echo "check: no /dev/fuse: skip the mount of nbdfuse"
elif [ -n "$foreign" ]; then
    echo "check: $foreign: skip the mount of nbdfuse"
elif ! ck_root true 2> /dev/null; then
    echo "check: no root and no sudo -n: skip the mount of nbdfuse"
else
    mkdir "$mp"
    trap 'fuse_stop; kill "$srv" 2> /dev/null || true; rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
    ck_root timeout -k 5 120 "$b/nbdfuse" -P "$work/nbdfuse.pid" "$mp" "$uri" 2> "$work/fuse.err" &
    fuse=$!
    n=0
    until [ -s "$work/nbdfuse.pid" ]; do
        n=$((n + 1))
        if [ "$n" -gt 600 ] || ! kill -0 "$fuse" 2> /dev/null; then
            cat "$work/fuse.err" >&2
            die "nbdfuse does not mount the export in 60 s"
        fi
        sleep 0.1
    done
    ck_root timeout -k 5 60 cmp "$work/a.img" "$mp/nbd" || die "the file of nbdfuse has other bytes than the export (or no answer in 60 s)"
    ck_root timeout -k 5 60 umount "$mp" || die "umount of the mount of nbdfuse fails"
    wait "$fuse" || die "nbdfuse ends with a fault: $(cat "$work/fuse.err")"
    echo "check: nbdfuse: the file $mp/nbd has the bytes of the export"
fi
kill "$srv"
wait "$srv" || true
ck_scratch "nbdinfo $version" /bin/nbdinfo --version
ck_end
