#!/bin/sh
# Check two release archives as the user that will use them. No block device.
#   sh pkgs/libnbd/check.sh --interop LIBNBD_BIN NTFS_BIN
set -eu
export LC_ALL=C
[ "$#" -eq 2 ] || { echo 'usage: interop.sh LIBNBD_BIN NTFS_BIN' >&2; exit 2; }
[ "$(id -u)" != 0 ] || { echo 'interop: run as a user, not root' >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
nbd=$(cd "$1" && pwd)
ntfs=$(cd "$2" && pwd)
umask 077
work=$(mktemp -d)
mnt=$work/mount
sock=$work/server.sock
server='' client=''
fail() { echo "interop: $*" >&2; exit 1; }
stop() {
    [ -z "$1" ] || { kill "$1" 2>/dev/null || :; wait "$1" 2>/dev/null || :; }
}
cleanup() {
    if mountpoint -q "$mnt"; then fusermount3 -uz "$mnt" || :; fi
    stop "$client"
    stop "$server"
    # Never remove paths below a live mount.
    if ! mountpoint -q "$mnt"; then rm -rf "$work"; fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
for tool in nbdkit fusermount3 mountpoint timeout; do
    command -v "$tool" >/dev/null || fail "no $tool"
done
if [ ! -r /dev/fuse ] || [ ! -w /dev/fuse ] || [ ! -c /dev/fuse ]; then
    fail 'the user cannot open /dev/fuse'
fi
mkdir "$mnt"
img=$work/disk
truncate -s 64M "$img"
"$ntfs/mkntfs" -Q -F -L INTEROP "$img" >"$work/format.log" 2>&1
head -c 262147 /dev/urandom > "$work/in.bin"
"$ntfs/ntfscp" -q "$img" "$work/in.bin" before.bin

start_server() {
    rm -f "$sock"
    nbdkit -f --exit-with-parent -U "$sock" "$@" file "$img" >"$work/server.log" 2>&1 &
    server=$!
    i=0
    until [ -S "$sock" ]; do
        i=$((i + 1))
        if [ "$i" -ge 100 ] || ! kill -0 "$server" 2>/dev/null; then
            cat "$work/server.log" >&2; fail 'no NBD socket'
        fi
        sleep 0.1
    done
}
start_mount() {
    # -P writes the pid after the FUSE mount is ready.
    rm -f "$work/ready"
    "$nbd/nbdfuse" -P "$work/ready" "$@" "$mnt" "$uri" >"$work/fuse.log" 2>&1 &
    client=$!
    i=0
    until [ -s "$work/ready" ] && mountpoint -q "$mnt"; do
        i=$((i + 1))
        if [ "$i" -ge 200 ] || ! kill -0 "$client" 2>/dev/null; then
            cat "$work/fuse.log" >&2; fail 'no FUSE mount'
        fi
        sleep 0.1
    done
}
end_mount() {
    timeout -k 2 15 fusermount3 -u "$mnt"
    wait "$client" || fail 'nbdfuse failed at unmount'
    client=''
}
uri="nbd+unix:///?socket=$sock"
start_server
[ "$(timeout 15 "$nbd/nbdinfo" --size "$uri")" = 67108864 ] || fail 'wrong NBD export size'
start_mount
timeout 30 cmp "$img" "$mnt/nbd"
timeout 30 "$ntfs/ntfscat" "$mnt/nbd" before.bin >"$work/read.bin"
cmp "$work/in.bin" "$work/read.bin"
timeout 30 "$ntfs/ntfscp" -q "$mnt/nbd" "$work/in.bin" after.bin
end_mount
timeout 30 "$nbd/nbdcopy" "$uri" "$work/result"
cmp "$img" "$work/result"
stop "$server"; server=''
"$ntfs/ntfscat" "$img" after.bin >"$work/read.bin"
cmp "$work/in.bin" "$work/read.bin"
"$ntfs/ntfsfix" -n "$img" >"$work/ntfsfix.log" || fail 'ntfsfix found a fault after unmount'
echo 'interop: nbdkit and nbdfuse: NTFS file write survived unmount; the whole disk matches'

sum=$(sha256sum "$img")
start_server --readonly
timeout 15 "$nbd/nbdinfo" --is read-only "$uri" || fail 'the server did not advertise a read-only export'
start_mount -r
timeout 30 cmp "$img" "$mnt/nbd"
# A read-only export must refuse an actual write, not just say it is read-only.
timeout -k 2 10 python3 -I - "$mnt/nbd" <<'PYTHON'
import errno
import os
import sys

try:
    fd = os.open(sys.argv[1], os.O_WRONLY)
    try:
        os.pwrite(fd, b"X", 512)
    finally:
        os.close(fd)
except OSError as exc:
    if exc.errno not in (errno.EROFS, errno.EACCES, errno.EPERM):
        raise
    print("interop: write refused:", errno.errorcode[exc.errno])
else:
    sys.exit("interop: the read-only mount accepted a write")
PYTHON
end_mount
stop "$server"; server=''
[ "$(sha256sum "$img")" = "$sum" ] || fail 'the read-only check changed the disk'
echo 'interop: the read-only export refused a write and did not change the disk'

# This extra mount needs a new user and mount namespace. Do not change
# host policy if the kernel does not permit it. The two tests above
# require FUSE, not a user namespace, and must not skip.
if unshare -r -m true 2>/dev/null; then
    sh "$here/../ntfs-3g/userns-check.sh" "$ntfs" "$img" "$work/in.bin" "$work"
else
    echo 'interop: unshare -r -m refused: no direct user-namespace NTFS mount'
fi
