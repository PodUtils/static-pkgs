#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets src and deps.
# Build the static virtiofsd in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions
# (the host, the tools, the libraries of the [[dep]]); the crate and its
# vendored crates are as in pkgs/ripgrep.
#
# Out: /out/source (the source, the same bytes on each host):
#   virtiofsd-VERSION.crate             the crate of crates.io
#   virtiofsd-VERSION-vendor.tar.xz     each crate of Cargo.lock (cargo vendor)
#   the source of libseccomp and libcap-ng
# and /out/dist:
#   virtiofsd-RELEASE-linux-ARCH.tar.gz   ./bin/virtiofsd
#   virtiofsd-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   virtiofsd-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

pkg=virtiofsd bin=virtiofsd
# The Rust toolchain of Alpine; autoconf, automake and libtool for
# libcap-ng, gperf for libseccomp.
start rust cargo autoconf automake libtool gperf

crate=$(basename "$PKG_SOURCE_TARBALL")
tree=$src/${crate%.crate}
vendor_asset=$pkg-$PKG_VERSION-vendor.tar.xz

# The SHA-256 of the crate, and the commit that it names.
download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$crate"
tar -xzf "/out/source/$crate" -C "$src"
[ -f "$tree/Cargo.toml" ] || die "$crate has no ${crate%.crate}/Cargo.toml"
grep -q "\"sha1\": \"$PKG_SOURCE_COMMIT\"" "$tree/.cargo_vcs_info.json" ||
    die "$crate is not of the commit $PKG_SOURCE_COMMIT (.cargo_vcs_info.json)"

# The tag is the commit, and each file of the commit in the crate has the
# same bytes. cargo package writes Cargo.toml and Cargo.lock for the
# crate: Cargo.toml.orig is Cargo.toml of the commit.
git_fetch "$PKG_SOURCE_REPO" "$PKG_SOURCE_REF"
tag_check "$PKG_SOURCE_REF" "$PKG_SOURCE_COMMIT" ""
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
if grep "^Only in $tree" /work/tree.diff | grep -v -e "^Only in $tree: .cargo_vcs_info.json\$" \
    -e "^Only in $tree: Cargo.toml.orig\$"; then
    die "the crate has files that are not in the commit (above)"
fi
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it in $crate has the same bytes"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# libseccomp and libcap-ng: static libraries only.
dep_ac libseccomp CFLAGS="-O2 -fPIC"
dep_libcap_ng
for f in libseccomp/lib/libseccomp.a libcap-ng/lib/libcap-ng.a; do
    [ -f "$deps/$f" ] || die "no static $f"
done

# Each crate of Cargo.lock, with its SHA-256 (cargo vendor checks it), in
# a tar with the same bytes on each host. The build reads only it.
export CARGO_HOME=/work/cargo
cd "$tree"
retry cargo vendor --locked --versioned-dirs /work/vendor > /work/vendor.toml
(cd /work && tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -cf - vendor) | xz -T1 -9 > "/out/source/$vendor_asset"
mkdir -p "$CARGO_HOME"
cat /work/vendor.toml >> "$CARGO_HOME/config.toml"
say "$vendor_asset: $(find /work/vendor -mindepth 1 -maxdepth 1 | wc -l) crates"

# A static binary: crt-static for the crates of the target (not for the
# build scripts of the host). libseccomp-sys and capng link the static
# libseccomp and libcap-ng (LIBSECCOMP_LINK_TYPE, LIBCAPNG_LINK_TYPE): a
# library of the kind dylib makes the link of libc dynamic. The features: seccomp (the default) and
# postcopy (the post-copy migration of vhost-user). GNU ld writes the map
# of the link; -C save-temps keeps the objects of rustc that it names.
target=$(rustc -vV | sed -n 's/^host: //p')
export LIBSECCOMP_LINK_TYPE=static LIBSECCOMP_LIB_PATH="$deps/libseccomp/lib"
export LIBCAPNG_LINK_TYPE=static LIBCAPNG_LIB_PATH="$deps/libcap-ng/lib"
features=seccomp,postcopy
cargo metadata --format-version 1 --frozen --filter-platform "$target" --features "$features" > /work/metadata.json
RUSTFLAGS="-C target-feature=+crt-static" \
    cargo rustc --release --frozen --target "$target" --bin "$bin" --features "$features" \
    --message-format=json-render-diagnostics -- -C save-temps -C "link-arg=-Wl,-Map=/work/maps/$bin.map" \
    > /work/cargo.json
out=$tree/target/$target/release/$bin
[ -x "$out" ] || die "no $out"
cd /
install -m 0755 "$out" "/work/stage/bin/$bin"
stage_check
b=/work/stage/bin/$bin
line=$("$b" --version | head -n1)
[ "$line" = "$pkg $PKG_VERSION" ] || die "$bin --version gives '$line'"
"$b" --help | grep -q -- '--shared-dir' || die "$bin --help has no --shared-dir"
"$b" --print-capabilities | grep -q '"fs"' || die "$bin --print-capabilities fails"
pack "$pkg" /work/stage

# Each input file of the link: owner virtiofsd (a crate: cargo-linked.py
# gives its version and the licence of its Cargo.toml; the source asset is
# the crate or the vendored crates), dep:NAME (libseccomp, libcap-ng),
# apk:NAME (a package of Alpine: the standard library of Rust, musl, the
# runtime of GCC).
suffix=$PKG_RELEASE-linux-$PKG_ARCH
python3 -I /scripts/link-inputs.py "/work/maps/$bin.map" "$tree" > /work/inputs.txt
python3 -I /recipe/cargo-linked.py /work/inputs.txt /work/cargo.json /work/metadata.json "$tree/target" \
    "$pkg" "$crate" "$vendor_asset" /work/rows.txt /work/other.txt
apk list --installed > /work/apk.list
while read -r f; do
    case $f in
        "$deps"/*)
            d=${f#"$deps"/}
            d=${d%%/*}
            printf '%s\tdep:%s\t%s\t-\t%s\n' "$f" "$d" "$(dep_get "$d" version)" "$(dep_get "$d" asset)" >> /work/rows.txt
            continue
            ;;
    esac
    pv=$(apk info -W "$f" 2> /dev/null | sed -n 's/.* is owned by //p')
    [ -n "$pv" ] || die "no owner of the input $f of the link"
    pn=$(echo "$pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
    lic=$(awk -v p="$pv " 'index($0, p) == 1' /work/apk.list | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
    printf '%s\tapk:%s\t%s\t%s\t-\n' "$f" "$pn" "${pv#"$pn"-}" "${lic:-unknown}" >> /work/rows.txt
done < /work/other.txt
# rustc puts the objects of a static native library into the rlib of its
# crate (libseccomp-sys, capng): the map names the rlib, not the library.
# Each static library of a [[dep]] is an input of the link.
for d in libseccomp:libseccomp.a libcap-ng:libcap-ng.a; do
    f=$deps/${d%%:*}/lib/${d#*:}
    grep -q "^$f	" /work/rows.txt && continue
    printf '%s\tdep:%s\t%s\t-\t%s\n' "$f" "${d%%:*}" "$(dep_get "${d%%:*}" version)" "$(dep_get "${d%%:*}" asset)" >> /work/rows.txt
done
{
    echo "# The input files of the static link of $bin."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    sort /work/rows.txt
} > "/out/dist/$pkg-$suffix.linked.txt"
for o in "$pkg" dep:libseccomp dep:libcap-ng; do
    grep -q "	$o	" "/out/dist/$pkg-$suffix.linked.txt" || die "linked.txt has no file of $o"
done
finish
