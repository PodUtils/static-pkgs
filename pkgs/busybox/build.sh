#!/bin/sh
# Build the fully static BusyBox in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* values of scripts/pkg.py env,
# PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   busybox-VERSION.tar.bz2, busybox-VERSION.tar.bz2.sig  the release
#                                       tarball of upstream and its signature
#   PATCH.patch                         each patch of pkg.toml (PKG_PATCHES)
# and /out/dist (the assets of this host):
#   busybox-RELEASE-linux-ARCH.tar.gz   ./bin/busybox
#   busybox-RELEASE-linux-ARCH.config   the configuration of the build
#   busybox-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   busybox-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "busybox: $*"; }
die() { echo "busybox: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

# Check the detached signature SIG of FILE by the key keys/SIGNER.asc.
# SIGNER is the fingerprint of the primary key; a subkey can sign.
verify() {
    gpg --dearmor < "/recipe/keys/$3.asc" > /work/signer.gpg
    gpgv --status-fd 1 --keyring /work/signer.gpg "$1" "$2" > /work/gpgv.status ||
        die "the signature $1 of $2 does not verify"
    awk -v k="$3" '$2 == "VALIDSIG" && ($3 == k || $NF == k) { ok = 1 } END { exit !ok }' /work/gpgv.status ||
        die "the signature $1 of $2 is not by $3"
    say "$(basename "$2"): signature of $3 passes"
}

# Set the option NAME of .config to VALUE (y, or n for "is not set").
setopt() {
    sed -i -e "/^CONFIG_$1=/d" -e "/^# CONFIG_$1 is not set\$/d" .config
    if [ "$2" = n ]; then
        echo "# CONFIG_$1 is not set" >> .config
    else
        echo "CONFIG_$1=$2" >> .config
    fi
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
: "${PKG_SOURCE_SIGNATURE:?}" "${PKG_SOURCE_SIGNER:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The build of BusyBox: a C compiler, make, perl (the scripts of the
# build) and the headers of Linux. No library of Alpine but musl and the
# runtime of GCC is in the link. python3 runs link-inputs.py.
retry apk add gcc make musl-dev linux-headers perl
retry apk add binutils bzip2 curl diffutils file git gpg gpgv gzip python3 tar

src=/work/src
name=$(basename "$PKG_SOURCE_TARBALL")
sig=$(basename "$PKG_SOURCE_SIGNATURE")
tree=$src/busybox-$PKG_VERSION
mkdir -p "$src" /out/dist /out/source

# The SHA-256 of pkg.toml and the signature of the release key.
# busybox.net does not answer for some minutes at times. The release
# busybox-1.38.0 of this repository holds the same two files as source
# assets: the checks below (SHA-256, signature) are the same for each copy.
mirror=https://github.com/PodUtils/static-pkgs/releases/download/busybox-$PKG_VERSION
fetch() {
    curl -qfsSL --retry 2 --connect-timeout 30 --max-time "$1" -o "$2" "$3" ||
        retry curl -qfsSL --max-time "$1" -o "$2" "$mirror/$(basename "$3")"
}
fetch 900 "/out/source/$name" "$PKG_SOURCE_TARBALL"
fetch 60 "/out/source/$sig" "$PKG_SOURCE_SIGNATURE"
(cd /out/source && echo "$PKG_SOURCE_TARBALL_SHA256  $name" | sha256sum -c - > /dev/null) ||
    die "$name has another SHA-256 than $PKG_SOURCE_TARBALL_SHA256"
verify "/out/source/$sig" "/out/source/$name" "$PKG_SOURCE_SIGNER"
tar -xjf "/out/source/$name" -C "$src"
[ -d "$tree" ] || die "$name has no busybox-$PKG_VERSION/"

# The tag is the commit, and each file of the commit has the same bytes in
# the tarball. The tarball leaves out the files .gitignore.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
mkdir -p /work/tree
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
rc=0
diff -rq --no-dereference /work/tree "$tree" > /work/tree.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of the commit and the tarball failed with exit $rc"
if grep -v '^Only in ' /work/tree.diff; then
    die "the tarball and the commit $PKG_SOURCE_COMMIT differ (above)"
fi
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it is in $name with the same bytes ($(grep -c "^Only in /work/tree" /work/tree.diff || true) files only in the commit)"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# The patches of pkg.toml, in order. Each one is a source asset.
for p in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
    (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p") || die "the patch $p does not apply"
    cp "/recipe/$p" "/out/source/$(basename "$p")"
    say "the patch $(basename "$p") applies"
done

# defconfig with a static link and tc (with ingress): the patch
# tc-cbq-linux-6.8.patch gives tc the CBQ definitions that Linux 6.8
# removed from its headers. scripts/trylink of BusyBox writes the map of the link to
# busybox_unstripped.map.
cd "$tree"
make defconfig > /dev/null
setopt STATIC y
setopt TC y
setopt FEATURE_TC_INGRESS y
# On i686, the SHA-NI code of hash_sha1_hwaccel_x86-32.S and
# hash_sha256_hwaccel_x86-32.S has relocations in .text, and the PIE link
# of Alpine stops ("read-only segment has dynamic relocations"). The
# build of i686 uses the C code of SHA-1 and SHA-256.
# Reproduce: build busybox 1.38.0 in the Alpine image of linux/386.
if [ "$PKG_ARCH" = i686 ]; then
    setopt SHA1_HWACCEL n
    setopt SHA256_HWACCEL n
fi
yes '' | make oldconfig > /dev/null
grep -qx 'CONFIG_STATIC=y' .config || die "make oldconfig removed CONFIG_STATIC"
grep -qx 'CONFIG_TC=y' .config || die "make oldconfig removed CONFIG_TC"
make -j"$(nproc)"
[ -x busybox_unstripped ] || die "no busybox_unstripped"
[ -f busybox_unstripped.map ] || die "no map of the link (busybox_unstripped.map)"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
bin=$stage/bin/busybox
mkdir -p "$stage/bin"
cp "$tree/busybox_unstripped" "$bin"
chmod 0755 "$bin"
strip "$bin"
readelf -lW "$bin" | grep -q 'Requesting program interpreter' && die "busybox asks for a program interpreter"
readelf -dW "$bin" | grep -q '(NEEDED)' && die "busybox has a NEEDED entry"
file "$bin"
line=$("$bin" --version)
echo "$line" | grep -q "^BusyBox v$PKG_VERSION " || die "busybox reports '$line', not v$PKG_VERSION"
# shellcheck disable=SC2016 # the shell of busybox expands it.
[ "$("$bin" sh -c 'echo $((6 * 7))')" = 42 ] || die "busybox sh fails"
"$bin" --list | grep -qx tc || die "busybox has no applet tc"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/busybox-$suffix.tar.gz"
gzip -t "/out/dist/busybox-$suffix.tar.gz"
cp "$tree/.config" "/out/dist/busybox-$suffix.config"

# Each input file of the link of busybox: its owner (busybox: the tree of
# the tarball; apk:NAME: a package of Alpine), its version, its licence
# and its source asset (scripts/pkg.py linked checks it).
apk list --installed > /work/apk.list
python3 -I /scripts/link-inputs.py "$tree/busybox_unstripped.map" "$tree" > /work/inputs.txt
{
    echo "# The input files of the static link of busybox."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            "$tree"/*) printf '%s\tbusybox\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            *)
                pv=$(apk info -W "$f" 2> /dev/null | sed -n 's/.* is owned by //p')
                [ -n "$pv" ] || die "no owner of the input $f of the link"
                pn=$(echo "$pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
                lic=$(awk -v p="$pv " 'index($0, p) == 1' /work/apk.list |
                    sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
                printf '%s\tapk:%s\t%s\t%s\t-\n' "$f" "$pn" "${pv#"$pn"-}" "${lic:-unknown}"
                ;;
        esac
    done < /work/inputs.txt
} > "/out/dist/busybox-$suffix.linked.txt"
grep -q "	busybox	" "/out/dist/busybox-$suffix.linked.txt" || die "linked.txt has no file of busybox"
cat "/out/dist/busybox-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of busybox $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# BusyBox $PKG_SOURCE_REF $PKG_SOURCE_COMMIT. The libraries of the link: busybox-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/busybox-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
