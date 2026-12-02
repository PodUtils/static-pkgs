#!/bin/sh
# Build the fully static bubblewrap (bwrap) in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* and DEP_* values of scripts/pkg.py
# env, PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   bubblewrap-VERSION.tar.xz           the release tarball of upstream
#   libcap-VERSION.tar.xz, libcap-VERSION.tar.sign  the tarball of libcap
#                                       and the signature of its tar
# and /out/dist (the assets of this host):
#   bwrap-RELEASE-linux-ARCH.tar.gz     ./bin/bwrap
#   bubblewrap-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   bubblewrap-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "bubblewrap: $*"; }
die() { echo "bubblewrap: $*" >&2; exit 1; }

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

# Download URL to OUT and check its SHA-256.
download() {
    retry curl -qfsSL --max-time 900 -o "$3" "$1"
    echo "$2  $3" | sha256sum -c - > /dev/null || die "$1 has another SHA-256 than $2"
    say "$1: SHA-256 $2"
}

# The value KEY of the [[dep]] NAME of pkg.toml. scripts/pkg.py env gives
# no signature and no signer of a dep: the build reads them here.
dep_get() {
    python3 -I -c 'import sys, tomllib
p = tomllib.load(open(sys.argv[1], "rb"))
print(next(d for d in p["dep"] if d["name"] == sys.argv[2])[sys.argv[3]])' /recipe/pkg.toml "$1" "$2"
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
: "${DEP_LIBCAP_VERSION:?}" "${DEP_LIBCAP_TARBALL:?}" "${DEP_LIBCAP_TARBALL_SHA256:?}" "${DEP_LIBCAP_ASSET:?}"
case $(uname -m) in
    x86_64) arch=amd64 ;;
    aarch64) arch=arm64 ;;
    *) die "no host $(uname -m)" ;;
esac
[ "$arch" = "$PKG_ARCH" ] || die "the container runs on $arch, not on $PKG_ARCH"

retry apk update
retry apk upgrade
# The build of bubblewrap (meson) and of libcap (make). libcap comes from
# the pinned tarball of [[dep]]; no other library of Alpine but musl and
# the runtime of GCC is in the link. python3 runs meson and
# link-inputs.py.
retry apk add gcc make musl-dev linux-headers meson samurai pkgconf python3
retry apk add binutils curl diffutils file git gpg gpgv gzip tar xz

src=/work/src
name=$(basename "$PKG_SOURCE_TARBALL")
tree=$src/bubblewrap-$PKG_VERSION
mkdir -p "$src" /work/maps /out/dist /out/source

# The tarball of bubblewrap: its SHA-256 (upstream signs no tarball).
download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$name"
tar -xJf "/out/source/$name" -C "$src"
[ -d "$tree" ] || die "$name has no bubblewrap-$PKG_VERSION/"

# The tag is the commit, and each file of the commit has the same bytes in
# the tarball (meson dist).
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
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it is in $name with the same bytes"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# libcap: the SHA-256 of pkg.toml, and the signature of the tar in the xz
# (kernel.org signs the tar).
cap_sig_url=$(dep_get libcap signature)
cap_signer=$(dep_get libcap signer)
cap_sig=$(basename "$cap_sig_url")
download "$DEP_LIBCAP_TARBALL" "$DEP_LIBCAP_TARBALL_SHA256" "/out/source/$DEP_LIBCAP_ASSET"
retry curl -qfsSL --max-time 60 -o "/out/source/$cap_sig" "$cap_sig_url"
xz -dc "/out/source/$DEP_LIBCAP_ASSET" > "/work/${DEP_LIBCAP_ASSET%.xz}"
verify "/out/source/$cap_sig" "/work/${DEP_LIBCAP_ASSET%.xz}" "$cap_signer"
tar -xf "/work/${DEP_LIBCAP_ASSET%.xz}" -C "$src"
rm -f "/work/${DEP_LIBCAP_ASSET%.xz}"
cap=$src/libcap-$DEP_LIBCAP_VERSION
[ -d "$cap" ] || die "$DEP_LIBCAP_ASSET has no libcap-$DEP_LIBCAP_VERSION/"

# The static libcap.a and libcap.pc in /work/deps/libcap. No shared
# library, no Go, no PAM module.
make -C "$cap/libcap" prefix=/work/deps/libcap lib=lib SHARED=no GOLANG=no PAM_CAP=no \
    -j"$(nproc)" install-static-cap
[ -f /work/deps/libcap/lib/libcap.a ] || die "no static libcap.a"
export PKG_CONFIG_PATH=/work/deps/libcap/lib/pkgconfig

# bwrap with -static; GNU ld writes the map of the link of bwrap to
# /work/maps/bwrap.map.
meson setup /work/out/bwrap "$tree" --prefix=/work/dst --buildtype=release \
    --prefer-static -Dselinux=disabled -Dman=disabled -Dtests=false \
    -Dbash_completion=disabled -Dzsh_completion=disabled \
    -Dc_link_args="-static -Wl,-Map=/work/maps/"
meson compile -C /work/out/bwrap
[ -x /work/out/bwrap/bwrap ] || die "no bwrap"

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
bin=$stage/bin/bwrap
mkdir -p "$stage/bin"
cp /work/out/bwrap/bwrap "$bin"
chmod 0755 "$bin"
strip "$bin"
readelf -lW "$bin" | grep -q 'Requesting program interpreter' && die "bwrap asks for a program interpreter"
readelf -dW "$bin" | grep -q '(NEEDED)' && die "bwrap has a NEEDED entry"
file "$bin"
[ "$("$bin" --version)" = "bubblewrap $PKG_VERSION" ] || die "bwrap does not report bubblewrap $PKG_VERSION"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/bwrap-$suffix.tar.gz"
gzip -t "/out/dist/bwrap-$suffix.tar.gz"

# Each input file of the link of bwrap: its owner (bubblewrap: the build
# directory of the tarball; dep:libcap: /work/deps/libcap; apk:NAME: a
# package of Alpine), its version, its licence and its source asset
# (scripts/pkg.py linked checks it).
apk list --installed > /work/apk.list
python3 -I /scripts/link-inputs.py /work/maps/bwrap.map /work/out/bwrap > /work/inputs.txt
{
    echo "# The input files of the static link of bwrap."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            /work/out/bwrap/* | "$tree"/*) printf '%s\tbubblewrap\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            /work/deps/libcap/*) printf '%s\tdep:libcap\t%s\t-\t%s\n' "$f" "$DEP_LIBCAP_VERSION" "$DEP_LIBCAP_ASSET" ;;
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
} > "/out/dist/bubblewrap-$suffix.linked.txt"
grep -q "	bubblewrap	" "/out/dist/bubblewrap-$suffix.linked.txt" || die "linked.txt has no file of bubblewrap"
grep -q "	dep:libcap	" "/out/dist/bubblewrap-$suffix.linked.txt" || die "linked.txt has no file of libcap"
cat "/out/dist/bubblewrap-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of bubblewrap $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# bubblewrap $PKG_SOURCE_REF $PKG_SOURCE_COMMIT, libcap $DEP_LIBCAP_VERSION. The libraries of the link: bubblewrap-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/bubblewrap-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
