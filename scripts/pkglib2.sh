# shellcheck disable=SC2154 # scripts/pkglib.sh sets tree.
# More common functions of the build of a package of T-016 (the second
# file: scripts/pkglib.sh is full). The build.sh of the package sources
# it after scripts/pkglib.sh (. /scripts/pkglib2.sh).

# Apply the patches of pkg.toml (PKG_PATCHES) in order on $tree (git
# apply); each patch is also a source asset.
apply_patches() {
    for p_f in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
        (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p_f") || die "the patch $p_f does not apply"
        cp "/recipe/$p_f" "/out/source/$(basename "$p_f")"
        say "the patch $(basename "$p_f") applies"
    done
}
