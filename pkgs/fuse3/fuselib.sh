# shellcheck disable=SC2154 # pkglib.sh sets dir and deps.
# The functions of libfuse for the build.sh of fuse3 and of the packages
# that build libfuse3 as a [[dep]] (fuse-overlayfs). They source
# /scripts/pkglib.sh, then this file (/recipe/fuselib.sh or
# /pkgs/fuse3/fuselib.sh). libfuse signs its tarballs with signify
# (OpenBSD), not with OpenPGP.
#
#   signify_check SIG FILE PUBKEY
#
# SIG: the file of signify (a comment line, then base64 of "Ed", the key
# number (8 bytes) and the Ed25519 signature (64 bytes)). PUBKEY: the
# public key of signify (a comment line, then base64 of "Ed", the key
# number and the Ed25519 key (32 bytes)). The key numbers must be the
# same. openssl checks the Ed25519 signature of the bytes of FILE. The
# function needs /work and the commands base64, od and openssl; it stops
# the build (die of pkglib.sh) on a fault.
signify_check() {
    g_w=/work/signify
    rm -rf "$g_w"
    mkdir -p "$g_w"
    sed -n 2p "$1" | base64 -d > "$g_w/sig.raw" || die "$1 is not a signature of signify"
    sed -n 2p "$3" | base64 -d > "$g_w/pub.raw" || die "$3 is not a key of signify"
    [ "$(wc -c < "$g_w/sig.raw")" -eq 74 ] || die "$1 is not a signature of signify"
    [ "$(wc -c < "$g_w/pub.raw")" -eq 42 ] || die "$3 is not a key of signify"
    g_a=$(head -c 10 "$g_w/sig.raw" | od -An -tx1 | tr -d ' \n')
    g_b=$(head -c 10 "$g_w/pub.raw" | od -An -tx1 | tr -d ' \n')
    [ "$g_a" = "$g_b" ] || die "the key number of $1 is not the one of $3"
    tail -c 64 "$g_w/sig.raw" > "$g_w/sig.bin"
    # The DER form of an Ed25519 public key: the fixed prefix of 12 bytes
    # (SubjectPublicKeyInfo, OID 1.3.101.112), then the 32 bytes.
    { printf '\060\052\060\005\006\003\053\145\160\003\041\000'; tail -c 32 "$g_w/pub.raw"; } > "$g_w/pub.der"
    openssl pkeyutl -verify -pubin -keyform DER -inkey "$g_w/pub.der" -rawin -in "$2" \
        -sigfile "$g_w/sig.bin" > /dev/null || die "the signature $1 of $2 does not verify with $3"
    say "$(basename "$2"): the signature of signify by $(basename "$3") passes"
    rm -rf "$g_w"
}

# The [[dep]] NAME: the tarball of libfuse 3 (its SHA-256, and its
# signature of signify by /recipe/keys/fuse-3.18.pub). Build the static
# libfuse3 into /work/deps/NAME with meson: no helpers, no examples, no
# tests, no io_uring (as the build of fuse3). The helper fusermount3 of
# the package fuse3 does the mounts of a user that is not root.
dep_libfuse3() {
    dep_source "$1"
    l_tar=/out/source/$(dep_get "$1" asset)
    retry curl -qfsSL --max-time 60 -o /work/libfuse.sig "$(dep_get "$1" tarball).sig"
    signify_check /work/libfuse.sig "$l_tar" /recipe/keys/fuse-3.18.pub
    meson setup "/work/build-$1" "$dir" --prefix="$deps/$1" --libdir=lib --sysconfdir=/etc \
        --buildtype=release --default-library=static --wrap-mode=nodownload -Dutils=false \
        -Dexamples=false -Dtests=false -Duseroot=false -Dinitscriptdir= -Denable-io-uring=false
    meson compile -C "/work/build-$1"
    meson install -C "/work/build-$1"
    [ -f "$deps/$1/lib/libfuse3.a" ] || die "no static libfuse3.a"
    dep_use "$1"
}
