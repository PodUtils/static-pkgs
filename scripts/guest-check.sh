#!/bin/sh
# Run the check.sh of a published release for a foreign host in a
# system-emulated guest (TCG), not under qemu-user (T-027).
#
#   sh scripts/guest-check.sh [--as user|root|both] HOST TAG [DIR]
#
# qemu-user gives no user namespaces, seccomp, ptrace or netlink of
# netfilter; a real kernel of the guest gives them. The command:
#
# 1. downloads the files of the guest of HOST (scripts/guest_check.py
#    pins HOST): the static qemu-system and the TCG kernel of podos (each
#    pinned by its SHA-256 in the signed SHA256SUMS of the podos
#    release), and the Alpine minirootfs of the architecture (pinned by
#    its SHA-256, and the signature of Alpine). armv7 and armv6 use the
#    kernel linux-virt of Alpine for aarch64 (CONFIG_COMPAT) and its
#    module tun;
# 2. adds python3, binutils (readelf of check-static.sh),
#    util-linux-misc (unshare, nsenter) and sudo (and the words of
#    GUEST_CHECK_APK) to the root file system with apk --root --arch of
#    the pinned Alpine image (docker; apk verifies each package by the
#    signed index of Alpine);
# 3. downloads the assets of the tag for HOST and its source assets,
#    checks each against SHA256SUMS of the release (and the bundle by
#    pod-release of podcrates, when the release has one), and gets
#    check-static.sh of podcrates at the pins of release.yml;
# 4. packs all into an initramfs (no root on the host) with the recipe
#    at the tag. In the copy of scripts/pkg.py the host has no emulate:
#    the guest runs its programs natively;
# 5. boots the guest (-smp GUEST_CHECK_SMP, default 2; -m GUEST_CHECK_MEM,
#    default 2G). scripts/guest-init.sh runs check.sh as the user check
#    (with sudo, as on a runner), as root, or both (--as; default both),
#    prints each log on the serial console and stops the guest;
# 6. gives each line "check: ..." a state of scripts/verify_release.py
#    (pass, skip-env, fail) in DIR/results.tsv, and prints the matrix.
#
# DIR (a new or empty directory; default a new directory of mktemp) gets
# the downloads, rootfs.tar, packages.txt (the apk packages of the
# guest), initramfs.cpio, console.log and results.tsv.
# GUEST_CHECK_CACHE: a directory that keeps the downloads and the root
# file systems for a later run (default DIR/cache).
# GUEST_CHECK_TIMEOUT: the time limit of the guest in seconds (14400).
# STATIC_PKGS_DOCKER_ARGS: more words for `docker run` (scripts/build.sh).
#
# Exit 0: no fail. 1: a fail. 64: a usage error. 69: a download failed.
set -eu
usage() {
    echo "usage: guest-check.sh [--as user|root|both] HOST TAG [DIR]" >&2
    exit 64
}
as="user root"
while [ "$#" -gt 0 ]; do
    case $1 in
        --as) [ "$#" -ge 2 ] || usage; as=$2; shift 2 ;;
        -*) usage ;;
        *) break ;;
    esac
done
case $as in user | root) ;; both) as='user root' ;; *) usage ;; esac
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then usage; fi
host=$1 tag=$2
root=$(cd "$(dirname "$0")/.." && pwd)
repo=PodUtils/static-pkgs
gc() { python3 -I "$root/scripts/guest_check.py" "$@"; }
vr() { python3 -I "$root/scripts/verify_release.py" "$@"; }
net() { echo "guest: $*" >&2; exit 69; }
tab=$(printf '\t')
qemu=$(gc host "$host" qemu) || exit 64
if [ -n "${3:-}" ]; then dir=$3; else dir=$(mktemp -d "${TMPDIR:-/tmp}/guest-$host-$tag.XXXXXX"); fi
mkdir -p "$dir"
[ -z "$(ls -A "$dir")" ] || { echo "guest: $dir is not empty" >&2; exit 64; }
dir=$(cd "$dir" && pwd)
cache=${GUEST_CHECK_CACHE:-$dir/cache}
mkdir -p "$cache" "$dir/assets" "$dir/guest" "$dir/ovl/gc/run/dist" "$dir/ovl/gc/run/source" "$dir/ovl/gc/modules"
cache=$(cd "$cache" && pwd)
retry() {
    r_n=1
    until "$@"; do
        [ "$r_n" -lt 5 ] || return 1
        sleep $((r_n * 5))
        r_n=$((r_n + 1))
    done
}
# shellcheck disable=SC2317 # retry runs fetch.
fetch() { curl -qfsSL --max-time 1800 -o "$1.part" "$2" && mv "$1.part" "$1"; }
# get SHA256 URL: a file of the cache, downloaded once and checked.
get() {
    g_f=$cache/$1-$(basename "$2")
    if [ ! -f "$g_f" ]; then
        retry fetch "$g_f.new" "$2" || net "cannot download $2"
        echo "$1  $g_f.new" | sha256sum -c - > /dev/null 2>&1 || { rm -f "$g_f.new"; net "$2 has another SHA-256 than $1"; }
        mv "$g_f.new" "$g_f"
    fi
    echo "$g_f"
}
signer=0482D84022F52DF1C4E7CD43293ACD0907D9495A
alpine_verify() {
    a_d=$(mktemp -d)
    retry fetch "$a_d/sig.asc" "$2.asc" || net "cannot download $2.asc"
    gpg --dearmor < "$root/scripts/keys/$signer.asc" > "$a_d/k.gpg"
    gpgv --status-fd 1 --keyring "$a_d/k.gpg" "$a_d/sig.asc" "$1" > "$a_d/status" 2> /dev/null ||
        { rm -rf "$a_d"; echo "guest: the signature of $2 does not verify" >&2; exit 1; }
    grep -q "VALIDSIG.* $signer\$\|VALIDSIG $signer " "$a_d/status" || { rm -rf "$a_d"; echo "guest: $2 is not signed by $signer" >&2; exit 1; }
    rm -rf "$a_d"
}

# 1. The files of the guest.
gc pins "$host" > "$dir/pins.tsv"
rootfs_gz='' netboot='' image=''
while IFS=$tab read -r kind sum url; do
    case $kind in
        image) image=$url; continue ;;
    esac
    f=$(get "$sum" "$url")
    case $kind in alpine) alpine_verify "$f" "$url" ;; esac
    case $url in
        */qemu-*.tar.gz) tar -xzf "$f" -C "$dir/guest" ;;
        */alpine-minirootfs-*) rootfs_gz=$f ;;
        */alpine-netboot-*) netboot=$f ;;
        *) cp "$f" "$dir/guest/kernel" ;;
    esac
done < "$dir/pins.tsv"
if [ -n "$netboot" ]; then
    tar -xzf "$netboot" -C "$dir/guest" boot/vmlinuz-virt boot/modloop-virt
    mv "$dir/guest/boot/vmlinuz-virt" "$dir/guest/kernel"
fi
echo "guest: $host: qemu-system-$qemu and $(gc host "$host" kernel) of podos or Alpine (pins.tsv)"

# 2. The root file system: the minirootfs and the apk packages.
apks="python3 binutils util-linux-misc sudo ${GUEST_CHECK_APK:-}"
alpine=$(gc host "$host" alpine)
key=$(printf '%s\n' "$rootfs_gz" "$apks" "$image" "$netboot" | sha256sum | cut -c1-16)
rfs=$cache/rootfs-$alpine-$key
if [ ! -f "$rfs/rootfs.tar" ]; then
    rm -rf "$rfs.new"
    mkdir -p "$rfs.new/in"
    cp "$rootfs_gz" "$rfs.new/in/minirootfs.tar.gz"
    [ -z "$netboot" ] || cp "$dir/guest/boot/modloop-virt" "$rfs.new/in/modloop"
    # shellcheck disable=SC2086 # STATIC_PKGS_DOCKER_ARGS is a list of words.
    docker run --rm -v "$rfs.new:/w" ${STATIC_PKGS_DOCKER_ARGS:-} "$image" /bin/sh -euc '
        mkdir /r
        tar -xzf /w/in/minirootfs.tar.gz -C /r
        apk --root /r --arch "$1" --no-scripts --no-cache --quiet add $2
        apk --root /r --arch "$1" info -v 2> /dev/null | sort > /w/packages.txt
        if [ -f /w/in/modloop ]; then
            apk --no-cache --quiet add squashfs-tools
            unsquashfs -q -d /m /w/in/modloop "modules/*/kernel/drivers/net/tun.ko*"
            find /m -name "tun.ko*" -exec cp {} /w/ \;
            [ ! -f /w/tun.ko.gz ] || gunzip /w/tun.ko.gz
        fi
        tar -C /r -cf /w/rootfs.tar .
        chown -R "$3" /w' sh "$alpine" "$apks" "$(id -u):$(id -g)" > "$dir/docker.log" 2>&1 ||
        { cat "$dir/docker.log" >&2; net "apk in $image failed (docker.log)"; }
    rm -rf "$rfs.new/in"
    rm -rf "$rfs"
    mv "$rfs.new" "$rfs"
fi
cp "$rfs/packages.txt" "$dir/packages.txt"
[ ! -f "$rfs/tun.ko" ] || cp "$rfs/tun.ko" "$dir/ovl/gc/modules/tun.ko"
echo "guest: $(wc -l < "$dir/packages.txt") apk packages of Alpine $alpine (packages.txt)"

# 3. The recipe at the tag, and the assets of HOST.
candidates=$(vr tag-names "$tag") || exit 64
if ! git -C "$root" rev-parse -q --verify "refs/tags/$tag^{commit}" > /dev/null; then
    retry git -C "$root" fetch -q --no-tags "https://github.com/$repo.git" "refs/tags/$tag:refs/tags/$tag" ||
        net "cannot fetch the tag $tag of $repo"
fi
name='' release=''
while IFS=$tab read -r n r; do
    if git -C "$root" cat-file -e "$tag:pkgs/$n/pkg.toml" 2> /dev/null; then
        name=$n release=$r
        break
    fi
done << EOF
$candidates
EOF
[ -n "$name" ] || { echo "guest: the tag $tag has no pkgs/NAME/pkg.toml" >&2; exit 64; }
mkdir "$dir/ovl/gc/recipe"
git -C "$root" archive "$tag" | tar -xf - -C "$dir/ovl/gc/recipe"
toml=$dir/ovl/gc/recipe/pkgs/$name/pkg.toml
vr pkg "$toml" hosts | grep -qx "$host" || { echo "guest: $host is not a host of $name at $tag" >&2; exit 64; }
check=$(vr pkg "$toml" build.check)
gc native "$dir/ovl/gc/recipe" "$host"
url() { echo "https://github.com/$repo/releases/download/$tag/$1" | sed 's/+/%2B/g'; }
retry fetch "$dir/assets/SHA256SUMS" "$(url SHA256SUMS)" || net "cannot download SHA256SUMS of $tag"
while read -r _ n; do
    n=${n#\*}
    case $n in
        *-linux-"$host".*) echo "dist $n" ;;
        release-index.json) echo "meta $n" ;;
        *-linux-* | *-Linux-* | SHA256SUMS* | *.attestation.jsonl) ;;
        *) echo "source $n" ;;
    esac
done < "$dir/assets/SHA256SUMS" > "$dir/want.txt"
grep -q '^dist ' "$dir/want.txt" || { echo "guest: SHA256SUMS of $tag has no asset of $host" >&2; exit 1; }
while read -r k n; do
    [ -f "$dir/assets/$n" ] || retry fetch "$dir/assets/$n" "$(url "$n")" || net "cannot download $n"
    [ "$k" = meta ] || cp "$dir/assets/$n" "$dir/ovl/gc/run/$k/$n"
done < "$dir/want.txt"
cut -d' ' -f2 "$dir/want.txt" > "$dir/names.txt"
(cd "$dir/assets" && awk 'NR == FNR { w[$1] = 1; next } { n = $2; sub(/^\*/, "", n) } n in w' "$dir/names.txt" SHA256SUMS | sha256sum -c --quiet -) ||
    { echo "guest: an asset of $tag has another SHA-256 than SHA256SUMS" >&2; exit 1; }
pin() { sed -n "s/^  $1: *//p" "$root/.github/workflows/release.yml" | head -n1; }
PODCRATES_TAG=$(pin PODCRATES_TAG) CHECK_STATIC_SHA256=$(pin CHECK_STATIC_SHA256)
POD_RELEASE_SHA256=$(pin POD_RELEASE_SHA256)
export PODCRATES_TAG CHECK_STATIC_SHA256 POD_RELEASE_SHA256
sh "$root/scripts/podcrates.sh" check-static "$dir/ovl/gc/check-static.sh" > "$dir/tools.log" 2>&1 || net "cannot get check-static.sh (tools.log)"
if curl -qfsSL --max-time 60 -o "$dir/assets/SHA256SUMS.sigstore.json" "$(url SHA256SUMS.sigstore.json)" 2> /dev/null; then
    sh "$root/scripts/podcrates.sh" pod-release "$dir/pod-release" >> "$dir/tools.log" 2>&1 || net "cannot get pod-release (tools.log)"
    # shellcheck disable=SC2046 # one word for each asset name.
    "$dir/pod-release" verify --repo "$repo" --tag "$tag" "$dir/assets" $(cat "$dir/names.txt") > "$dir/bundle.log" 2>&1 ||
        { tail -n3 "$dir/bundle.log" >&2; echo "guest: the bundle of $tag does not verify (bundle.log)" >&2; exit 1; }
    echo "guest: pod-release verify: $(tail -n1 "$dir/bundle.log")"
else
    echo "guest: $tag has no SHA256SUMS.sigstore.json: SHA256SUMS is not verified"
fi
echo "guest: $name $release for $host: $(grep -c '^dist ' "$dir/want.txt") assets, $(grep -c '^source ' "$dir/want.txt") source assets"

# 4. The initramfs.
cp "$root/scripts/guest-init.sh" "$dir/ovl/init"
chmod 0755 "$dir/ovl/init"
printf 'HOST=%s\nNAME=%s\nRELEASE=%s\nCHECK=%s\nAS="%s"\nPERS=%s\n' "$host" "$name" "$release" "$check" "$as" \
    "$(gc host "$host" personality)" > "$dir/ovl/gc/env"
gc cpio "$dir/initramfs.cpio" "$rfs/rootfs.tar" "$dir/ovl"

# 5. The guest.
console=$(gc host "$host" console)
# shellcheck disable=SC2046 # the words of the machine.
set -- "$dir/guest/bin/qemu-system-$qemu" $(gc host "$host" args) -L "$dir/guest/share/qemu" \
    -smp "${GUEST_CHECK_SMP:-2}" -m "${GUEST_CHECK_MEM:-2G}" -nographic -no-reboot -nic none \
    -kernel "$dir/guest/kernel" -initrd "$dir/initramfs.cpio" \
    -append "console=$console panic=-1 quiet loglevel=1 rdinit=/init"
echo "guest: $*" > "$dir/qemu.cmd"
echo "guest: boot $host (as $as), console in $dir/console.log"
start=$(date +%s)
rc=0
timeout "${GUEST_CHECK_TIMEOUT:-14400}" "$@" < /dev/null > "$dir/console.log" 2>&1 || rc=$?
secs=$(($(date +%s) - start))
echo "guest: qemu exit $rc after $secs s"

# 6. The states.
gc console "$host" "$dir/console.log" > "$dir/results.tsv"
grep '^@gc: ' "$dir/console.log" | tr -d '\r' | sed 's/^@gc: /guest: /' || true
echo "guest: $tag on $host in a guest ($secs s)"
mrc=0
vr matrix "$dir/results.tsv" > "$dir/matrix.txt" || mrc=$?
grep -v '^release: ' "$dir/matrix.txt" || true
exit "$mrc"
