#!/bin/sh
# Build the static ripgrep (rg) in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* values of scripts/pkg.py env,
# PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   ripgrep-VERSION.crate               the crate of crates.io
#   ripgrep-VERSION-vendor.tar.xz       each crate of Cargo.lock (cargo vendor)
# and /out/dist:
#   ripgrep-RELEASE-linux-ARCH.tar.gz   ./bin/rg
#   ripgrep-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   ripgrep-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

pkg=ripgrep bin=rg
say() { echo "$pkg: $*"; }
die() { echo "$pkg: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The Rust toolchain of Alpine; gcc and make build jemalloc
# (tikv-jemalloc-sys). The tools of this script.
retry apk add rust cargo gcc musl-dev make python3
retry apk add binutils curl diffutils file git gzip tar xz

crate=$(basename "$PKG_SOURCE_TARBALL")
tree=/work/src/${crate%.crate}
vendor_asset=$pkg-$PKG_VERSION-vendor.tar.xz
mkdir -p /work/src /work/maps /out/dist /out/source

# The SHA-256 of the crate, and the commit that it names.
retry curl -qfsSL --max-time 900 -o "/out/source/$crate" "$PKG_SOURCE_TARBALL"
(cd /out/source && echo "$PKG_SOURCE_TARBALL_SHA256  $crate" | sha256sum -c - > /dev/null) ||
    die "$crate has another SHA-256 than $PKG_SOURCE_TARBALL_SHA256"
tar -xzf "/out/source/$crate" -C /work/src
[ -f "$tree/Cargo.toml" ] || die "$crate has no ${crate%.crate}/Cargo.toml"
grep -q "\"sha1\": \"$PKG_SOURCE_COMMIT\"" "$tree/.cargo_vcs_info.json" ||
    die "$crate is not of the commit $PKG_SOURCE_COMMIT (.cargo_vcs_info.json)"
say "$crate: SHA-256 $PKG_SOURCE_TARBALL_SHA256, of the commit $PKG_SOURCE_COMMIT"

# The tag is the commit, and each file of the commit in the crate has the
# same bytes. cargo package leaves out the other crates of the workspace,
# and writes Cargo.toml and Cargo.lock for the crate: Cargo.toml.orig is
# Cargo.toml of the commit.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
mkdir -p /work/tree
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
cmp -s /work/tree/Cargo.toml "$tree/Cargo.toml.orig" || die "Cargo.toml.orig of $crate is not Cargo.toml of the commit"
rc=0
diff -rq --no-dereference /work/tree "$tree" > /work/tree.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of the commit and the crate failed with exit $rc"
if grep -v -e '^Only in ' -e "^Files /work/tree/Cargo.toml and $tree/Cargo.toml differ\$" \
    -e "^Files /work/tree/Cargo.lock and $tree/Cargo.lock differ\$" /work/tree.diff; then
    die "the crate and the commit $PKG_SOURCE_COMMIT differ (above)"
fi
grep "^Only in $tree" /work/tree.diff | grep -v -e "^Only in $tree: .cargo_vcs_info.json\$" \
    -e "^Only in $tree: Cargo.toml.orig\$" && die "the crate has files that are not in the commit (above)"
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it in $crate has the same bytes"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# Each crate of Cargo.lock, with its SHA-256 (cargo vendor checks it), in
# a tar with the same bytes on each host. The build reads only it.
export CARGO_HOME=/work/cargo
cd "$tree"
retry cargo vendor --locked --versioned-dirs /work/vendor > /work/vendor.toml
(cd /work && tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -cf - vendor) | xz -T1 -9 > "/out/source/$vendor_asset"
cat /work/vendor.toml >> "$CARGO_HOME/config.toml"
say "$vendor_asset: $(find /work/vendor -mindepth 1 -maxdepth 1 | wc -l) crates"

# A static binary: crt-static for the crates of the target (not for the
# build scripts of the host). GNU ld writes the map of the link of the
# binary; -C save-temps keeps the objects of rustc that it names. On
# arm64, jemalloc takes pages up to 64 KiB (the host of the build has 4
# KiB pages; a host with 16 or 64 KiB pages runs the binary too).
target=$(rustc -vV | sed -n 's/^host: //p')
[ "$PKG_ARCH" = amd64 ] || export JEMALLOC_SYS_WITH_LG_PAGE=16
# The feature pcre2 (rg -P): pcre2-sys builds PCRE2 (BSD-3-Clause) from
# its vendored source, statically.
export PCRE2_SYS_STATIC=1
cargo metadata --format-version 1 --frozen --filter-platform "$target" --features pcre2 > /work/metadata.json
RUSTFLAGS='-C target-feature=+crt-static' cargo rustc --release --frozen --target "$target" --bin "$bin" --features pcre2 \
    --message-format=json-render-diagnostics -- -C save-temps -C "link-arg=-Wl,-Map=/work/maps/$bin.map" \
    > /work/cargo.json
out=$tree/target/$target/release/$bin
[ -x "$out" ] || die "no $out"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
mkdir -p "$stage/bin"
cp "$out" "$stage/bin/$bin"
chmod 0755 "$stage/bin/$bin"
strip "$stage/bin/$bin"
readelf -lW "$stage/bin/$bin" | grep -q 'Requesting program interpreter' && die "$bin asks for a program interpreter"
readelf -dW "$stage/bin/$bin" | grep -q '(NEEDED)' && die "$bin has a NEEDED entry"
file "$stage/bin/$bin"
line=$("$stage/bin/$bin" --version | head -1)
case $line in "$pkg $PKG_VERSION" | "$pkg $PKG_VERSION "*) ;; *) die "$bin reports '$line', not $pkg $PKG_VERSION" ;; esac
"$stage/bin/$bin" --version | grep -q '^PCRE2 .* is available' || die "$bin has no PCRE2"
echo a1b | "$stage/bin/$bin" -P '(?<=a)[0-9](?=b)' > /dev/null || die "$bin -P does not match"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/$pkg-$suffix.tar.gz"
gzip -t "/out/dist/$pkg-$suffix.tar.gz"

# Each input file of the link: owner ripgrep (a crate: cargo-linked.py
# gives its version and the licence of its Cargo.toml; the source asset is
# the crate or the vendored crates), apk:NAME (a package of Alpine: the
# standard library of Rust, musl, the runtime of GCC).
python3 -I /scripts/link-inputs.py "/work/maps/$bin.map" "$tree" > /work/inputs.txt
python3 -I /recipe/cargo-linked.py /work/inputs.txt /work/cargo.json /work/metadata.json "$tree/target" \
    "$pkg" "$crate" "$vendor_asset" /work/rows.txt /work/other.txt
apk list --installed > /work/apk.list
while read -r f; do
    pv=$(apk info -W "$f" 2> /dev/null | sed -n 's/.* is owned by //p')
    [ -n "$pv" ] || die "no owner of the input $f of the link"
    pn=$(echo "$pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
    lic=$(awk -v p="$pv " 'index($0, p) == 1' /work/apk.list | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
    printf '%s\tapk:%s\t%s\t%s\t-\n' "$f" "$pn" "${pv#"$pn"-}" "${lic:-unknown}" >> /work/rows.txt
done < /work/other.txt
{
    echo "# The input files of the static link of $bin."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    sort /work/rows.txt
} > "/out/dist/$pkg-$suffix.linked.txt"
grep -q "	$pkg	" "/out/dist/$pkg-$suffix.linked.txt" || die "linked.txt has no file of $pkg"

{
    echo "# The packages of Alpine in the build of $pkg $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# $pkg $PKG_SOURCE_REF $PKG_SOURCE_COMMIT, $(rustc --version), target $target. The files of the link: $pkg-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/$pkg-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
