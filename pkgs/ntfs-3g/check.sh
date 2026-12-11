#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of ntfs-3g on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/ntfs-3g/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of NTFS-3G in ./bin (static ELF files
# with no setuid bit, and links). Each program reports the version of
# pkg.toml. The ntfsprogs need no FUSE: mkntfs makes a file system in a
# file of 64 MiB; ntfscp writes a file into it, and ntfscat reads it back
# with the same bytes; ntfsls, ntfsinfo, ntfslabel, ntfsfix -n,
# ntfs-3g.probe, ntfsresize --info, ntfscluster and ntfsclone with
# ntfscmp read it. A mount with ntfs-3g needs /dev/fuse, and root or a
# user namespace (the internal FUSE runs mount(2) itself; it runs no
# fusermount). As a user with unshare -r -m, and as root (or sudo -n),
# the check mounts, writes a file, unmounts, reads the file with ntfscat
# and runs ntfsfix -n. Else it tells the reason and skips that mount.
# ntfs-3g reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="mkntfs ntfscp ntfscat ntfsls ntfsinfo ntfsfix ntfsclone ntfsresize ntfslabel ntfsundelete
    ntfscluster ntfscmp ntfswipe ntfstruncate ntfsrecover ntfsusermap ntfssecaudit
    ntfsdump_logfile ntfsmftalloc ntfsmove ntfsck ntfsfallocate"
# shellcheck disable=SC2046 # one word for each program.
ck_members ntfs-3g ./bin/ntfs-3g ./bin/lowntfs-3g ./bin/ntfs-3g.probe ./bin/mount.ntfs-3g \
    ./bin/mount.lowntfs-3g ./bin/mkfs.ntfs $(for p in $progs; do echo "./bin/$p"; done)
ck_static
b=$root/bin
[ -z "$(find "$root" -perm -4000 -o -perm -2000)" ] || die "a file of the archive has a setuid or setgid bit"
for p in ntfs-3g lowntfs-3g; do
    ck_line "$p $version integrated FUSE 28" "$b/$p" --version
done
for p in ntfs-3g.probe $progs; do
    # ntfssecaudit gives its own version first; some give the path of argv[0].
    l=$("$b/$p" --version 2>&1 | grep -m1 -F "$p v$version") || die "$p --version gives no '$p v$version'"
    echo "check: $p: $l"
done
[ "$(readlink "$b/mount.ntfs-3g")" = ntfs-3g ] || die "mount.ntfs-3g is not a link to ntfs-3g"

img=$work/img
truncate -s 64M "$img"
"$b/mkntfs" -Q -F -L TST "$img" > /dev/null 2>&1 || die "mkntfs fails on a file"
head -c 300000 /dev/urandom > "$work/in.bin"
"$b/ntfscp" -q "$img" "$work/in.bin" in.bin
"$b/ntfscat" "$img" in.bin > "$work/out.bin"
cmp "$work/in.bin" "$work/out.bin" || die "ntfscat does not give the bytes of ntfscp"
echo "check: mkntfs, ntfscp and ntfscat: a file of 300000 bytes goes in and out with the same bytes"
"$b/ntfsls" "$img" | grep -qx in.bin || die "ntfsls does not list in.bin"
"$b/ntfsinfo" -m "$img" | grep -q 'Volume Name: *TST' || die "ntfsinfo -m does not give the label"
"$b/ntfsinfo" -F /in.bin "$img" | grep -q 'Data size:[[:space:]]*300000 ' || die "ntfsinfo -F does not give the size of in.bin"
[ "$("$b/ntfslabel" "$img")" = TST ] || die "ntfslabel does not read the label"
"$b/ntfslabel" "$img" NEW
[ "$("$b/ntfslabel" "$img")" = NEW ] || die "ntfslabel does not set the label"
"$b/ntfsfix" -n "$img" > /dev/null || die "ntfsfix -n finds faults"
"$b/ntfs-3g.probe" --readwrite "$img" || die "ntfs-3g.probe --readwrite does not accept the volume"
"$b/ntfsresize" --info --force "$img" > "$work/resize.txt" 2>&1 || die "ntfsresize --info fails: $(cat "$work/resize.txt")"
"$b/ntfscluster" --info "$img" > /dev/null 2>&1 || die "ntfscluster --info fails"
"$b/ntfsclone" -q --overwrite "$work/img2" "$img" > /dev/null 2>&1 || die "ntfsclone fails"
"$b/ntfscmp" "$img" "$work/img2" > "$work/cmp.txt" 2>&1 || die "ntfscmp finds differences: $(cat "$work/cmp.txt")"
echo "check: ntfsls, ntfsinfo, ntfslabel, ntfsfix -n, ntfs-3g.probe, ntfsresize, ntfscluster, ntfsclone and ntfscmp run on the file"

# The mount: /dev/fuse and root (directly or by sudo -n, ck_root). A
# bound (timeout) stops each step; a timeout is a fault. The trap kills
# ntfs-3g and unmounts before it removes the work directory.
mnt=$work/mnt
mount_stop() {
    # The bracket keeps the pattern from matching the command line of
    # sudo and env of ck_root, which hold the pattern itself: a match
    # there kills the check (exit code 137).
    ck_root pkill -KILL -f "$b/[n]tfs-3g -o no_detach" 2> /dev/null || true
    ck_root umount -l "$mnt" 2> /dev/null || true
    return 0
}
mount_check() {
    mkdir "$mnt"
    trap 'mount_stop; rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
    ck_root timeout -k 5 120 "$b/ntfs-3g" -o no_detach "$img" "$mnt" > "$work/mount.txt" 2>&1 &
    pid=$!
    n=0
    until grep -q " $mnt fuse" /proc/mounts; do
        n=$((n + 1))
        if [ "$n" -gt 50 ] || ! kill -0 "$pid" 2> /dev/null; then
            wait "$pid" || true
            die "ntfs-3g does not mount: $(cat "$work/mount.txt")"
        fi
        sleep 0.2
    done
    ck_root timeout -k 5 60 cp "$work/in.bin" "$mnt/mounted.bin" || die "cp into the mount fails (or no answer in 60 s)"
    ck_root timeout -k 5 60 cmp "$work/in.bin" "$mnt/in.bin" || die "the file of ntfscp in the mount has other bytes (or no answer in 60 s)"
    ck_root timeout -k 5 60 umount "$mnt" || die "umount of the mount of ntfs-3g fails"
    wait "$pid" || die "ntfs-3g fails at the unmount: $(cat "$work/mount.txt")"
    "$b/ntfscat" "$img" mounted.bin > "$work/out2.bin"
    cmp "$work/in.bin" "$work/out2.bin" || die "ntfscat does not give the bytes of the file of the mount"
    "$b/ntfsfix" -n "$img" > /dev/null || die "ntfsfix -n finds faults after the mount"
    echo "check: ntfs-3g mounts the file, writes a file, unmounts; ntfscat reads it; ntfsfix -n finds no fault"
}
# The mount as a user: a new user and mount namespace (unshare -r -m)
# mounts, writes a file and unmounts (patches/userns-setgroups.patch).
# A bound of 120 s (timeout) kills the namespaces (-p -f: each process).
userns_check() {
    mkdir "$work/mnt2"
    # shellcheck disable=SC2016 # the inner shell expands its arguments.
    timeout -k 5 120 unshare -r -m -p -f --kill-child sh -c '"$1" -o no_detach "$2" "$3" & p=$!; i=0
        until grep -q " $3 fuse" /proc/self/mounts; do
            i=$((i + 1)); { [ "$i" -lt 50 ] && kill -0 "$p"; } || exit 1; sleep 0.2
        done
        cp "$4" "$3/userns.bin" && umount "$3" && wait "$p"' sh "$b/ntfs-3g" "$img" "$work/mnt2" "$work/in.bin" \
        > "$work/userns.txt" 2>&1 || die "ntfs-3g in a user namespace fails: $(cat "$work/userns.txt")"
    "$b/ntfscat" "$img" userns.bin > "$work/out3.bin"
    cmp "$work/in.bin" "$work/out3.bin" || die "ntfscat does not give the bytes of the file of the user-namespace mount"
    "$b/ntfsfix" -n "$img" > /dev/null || die "ntfsfix -n finds faults after the user-namespace mount"
    echo "check: as a user, ntfs-3g in a user namespace mounts the file, writes a file, unmounts; ntfscat reads it"
}
foreign=$(ck_fuse_foreign "$b/ntfs-3g")
if [ ! -c /dev/fuse ]; then
    echo "check: no /dev/fuse: skip each mount with ntfs-3g"
elif [ -n "$foreign" ]; then
    echo "check: $foreign: skip each mount with ntfs-3g"
else
    if [ "$(id -u)" = 0 ]; then
        echo "check: the check runs as root: skip the mount as a user in a user namespace"
    elif [ ! -r /dev/fuse ] || [ ! -w /dev/fuse ]; then
        echo "check: the user cannot open /dev/fuse: skip the mount as a user in a user namespace"
    elif ! unshare -r -m true 2> /dev/null; then
        echo "check: unshare -r -m fails (no user namespace for a user): skip the mount as a user"
    else
        userns_check
    fi
    if ck_root true 2> /dev/null; then
        mount_check
    else
        echo "check: no root and no sudo -n: skip the mount with ntfs-3g as root"
    fi
fi
ck_scratch "ntfs-3g $version integrated FUSE 28" /bin/ntfs-3g --version
ck_end
