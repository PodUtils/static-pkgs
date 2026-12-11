#!/bin/sh
# Check an NTFS mount in a private user and mount namespace.
# The caller owns WORK. It must not contain a directory named mnt2.
set -eu
[ "$#" -eq 4 ] || { echo "usage: userns-check.sh BIN DISK INPUT WORK" >&2; exit 2; }
b=$1 img=$2 input=$3 mnt=$4/mnt2 log=$4/userns.txt out=$4/out3.bin
die() { echo "check: $*" >&2; exit 1; }
mkdir "$mnt"
# shellcheck disable=SC2016 # the inner shell expands its arguments.
timeout -k 5 120 unshare -r -m -p -f --kill-child sh -c '"$1" -o no_detach "$2" "$3" & p=$!; i=0
    until grep -q " $3 fuse" /proc/self/mounts; do
        i=$((i + 1)); { [ "$i" -lt 50 ] && kill -0 "$p"; } || exit 1; sleep 0.2
    done
    cp "$4" "$3/userns.bin" && umount "$3" && wait "$p"' sh "$b/ntfs-3g" "$img" "$mnt" "$input" \
    > "$log" 2>&1 || die "ntfs-3g in a user namespace fails: $(cat "$log")"
"$b/ntfscat" "$img" userns.bin > "$out"
cmp "$input" "$out" || die "ntfscat does not give the bytes of the file of the user-namespace mount"
"$b/ntfsfix" -n "$img" > /dev/null || die "ntfsfix -n finds faults after the user-namespace mount"
echo "check: as a user, ntfs-3g in a user namespace mounts the file, writes a file, unmounts; ntfscat reads it"
