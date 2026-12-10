#!/bin/sh
# The build of a mirror package (pkg.toml with [mirror]): the static
# binaries of an official release of upstream, pinned by SHA-256. A
# package runs it from its build.sh: exec /bin/sh /scripts/mirror.sh.
#
# In: /recipe (pkgs/NAME, read-only), the values of scripts/pkg.py env
# (PKG_MIRROR_URL, PKG_MIRROR_SHA256, PKG_MIRROR_BINARIES and
# PKG_MIRROR_MULTICALL of the host, and [source]), PKG_OUT_OWNER (UID:GID
# of the files of /out).
# Out: /out/dist/NAME-RELEASE-linux-ARCH.tar.gz (./bin/BINARY for each
# binary; with mirror.multicall, each binary after the first is a
# symbolic link to the first: the multi-call binary takes its tool from
# argv[0]), NAME-RELEASE-linux-ARCH.linked.txt (each binary, its owner and
# its source asset), NAME-RELEASE-linux-ARCH.components.txt (the asset of
# upstream), and the source of [source] in /out/source.
# mirror.extra (PKG_MIRROR_EXTRA): each SRC:DEST copies the file or the
# directory SRC of the top directory of the asset to ./DEST of the
# archive (the lib/ of zig). With /recipe/keys/minisign.pub, the asset
# and the source tarball must have a good minisign signature (URL.minisig).
# With /recipe/keys/allowed_signers, the tag of [source] must have a good
# SSH signature of the tagger (tag_check of scripts/pkglib.sh).
set -eu
say() { echo "mirror: $*"; }
die() { echo "mirror: $*" >&2; exit 1; }
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}
: "${PKG_NAME:?}" "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_MIRROR_URL:?}" "${PKG_MIRROR_SHA256:?}" "${PKG_MIRROR_BINARIES:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk add --no-cache binutils curl file git gpg gpgv tar unzip xz zstd
[ ! -f /recipe/keys/minisign.pub ] || retry apk add --no-cache minisign
[ ! -f /recipe/keys/allowed_signers ] || retry apk add --no-cache openssh-keygen
mkdir -p /work/in /work/x /work/stage/bin /out/dist /out/source

# The asset of upstream, by its SHA-256.
name=$(basename "$PKG_MIRROR_URL")
first=$(echo "$PKG_MIRROR_BINARIES" | cut -d, -f1)
retry curl -qfsSL --max-time 900 -o "/work/in/$name" "$PKG_MIRROR_URL"
(cd /work/in && echo "$PKG_MIRROR_SHA256  $name" | sha256sum -c - > /dev/null) ||
    die "$name has another SHA-256 than $PKG_MIRROR_SHA256"
say "$name: SHA-256 $PKG_MIRROR_SHA256 passes"
# The minisign signature URL.minisig of the file FILE by keys/minisign.pub.
minisig() {
    [ -f /recipe/keys/minisign.pub ] || return 0
    retry curl -qfsSL --max-time 60 -o "/work/$(basename "$1").minisig" "$1.minisig"
    minisign -V -q -p /recipe/keys/minisign.pub -m "$2" -x "/work/$(basename "$1").minisig" ||
        die "the minisign signature of $(basename "$1") does not verify"
    say "$(basename "$1"): the minisign signature of keys/minisign.pub passes"
}
minisig "$PKG_MIRROR_URL" "/work/in/$name"
case $name in
    *.tar.gz | *.tgz) tar -xzf "/work/in/$name" -C /work/x ;;
    *.tar.xz) tar -xJf "/work/in/$name" -C /work/x ;;
    *.tar.zst) tar --zstd -xf "/work/in/$name" -C /work/x ;;
    *.zip | *.whl) unzip -q "/work/in/$name" -d /work/x ;;
    *) cp "/work/in/$name" "/work/x/$first" ;;
esac

# Each binary: one regular file of that name in the asset, a static ELF.
# With mirror.multicall, each binary after the first is a symbolic link
# to the first.
for b in $(echo "$PKG_MIRROR_BINARIES" | tr , ' '); do
    if [ -n "${PKG_MIRROR_MULTICALL:-}" ] && [ "$b" != "$first" ]; then
        ln -s "$first" "/work/stage/bin/$b"
        continue
    fi
    found=$(find /work/x -type f -name "$b")
    [ -n "$found" ] || die "$name has no file $b"
    [ "$(echo "$found" | wc -l)" = 1 ] || die "$name has more than one file $b: $found"
    install -m 0755 "$found" "/work/stage/bin/$b"
    # mirror.unwrap: the wrapper writes the program that it unpacks at each
    # start; the archive holds the program (no temp file, no execve).
    if [ -n "${PKG_MIRROR_UNWRAP:-}" ]; then
        # shellcheck disable=SC2046 # the words of mirror.unwrap.
        "/work/stage/bin/$b" $(echo "$PKG_MIRROR_UNWRAP" | tr , ' ') /work/unwrapped || die "$b does not unwrap"
        install -m 0755 /work/unwrapped "/work/stage/bin/$b"
        say "$b: the program of the wrapper ($(wc -c < "/work/stage/bin/$b") bytes)"
    fi
    readelf -lW "/work/stage/bin/$b" | grep -q 'Requesting program interpreter' && die "$b asks for a program interpreter"
    readelf -dW "/work/stage/bin/$b" 2> /dev/null | grep -q '(NEEDED)' && die "$b has a NEEDED entry"
    file "/work/stage/bin/$b"
done

# mirror.extra: each SRC:DEST, SRC in the one top directory of the asset.
if [ -n "${PKG_MIRROR_EXTRA:-}" ]; then
    top=$(find /work/x -mindepth 1 -maxdepth 1)
    if [ "$(echo "$top" | wc -l)" != 1 ] || [ ! -d "$top" ]; then die "$name has not one top directory"; fi
    for e in $(echo "$PKG_MIRROR_EXTRA" | tr , ' '); do
        [ -e "$top/${e%%:*}" ] || die "$name has no ${e%%:*}"
        mkdir -p "$(dirname "/work/stage/${e#*:}")"
        cp -R "$top/${e%%:*}" "/work/stage/${e#*:}"
        say "${e%%:*} of $name is ./${e#*:} ($(find "/work/stage/${e#*:}" -type f | wc -l) files)"
    done
fi

# The source of upstream: the tarball by its SHA-256 (its signature when
# pkg.toml gives one), and the tag of [source] is the commit.
src=$(basename "$PKG_SOURCE_TARBALL")
retry curl -qfsSL --max-time 900 -o "/out/source/$src" "$PKG_SOURCE_TARBALL"
(cd /out/source && echo "$PKG_SOURCE_TARBALL_SHA256  $src" | sha256sum -c - > /dev/null) ||
    die "$src has another SHA-256 than $PKG_SOURCE_TARBALL_SHA256"
minisig "$PKG_SOURCE_TARBALL" "/out/source/$src"
if [ -n "${PKG_SOURCE_SIGNATURE:-}" ]; then
    sig=$(basename "$PKG_SOURCE_SIGNATURE")
    retry curl -qfsSL --max-time 60 -o "/out/source/$sig" "$PKG_SOURCE_SIGNATURE"
    gpg --dearmor < "/recipe/keys/$PKG_SOURCE_SIGNER.asc" > /work/signer.gpg
    gpgv --status-fd 1 --keyring /work/signer.gpg "/out/source/$sig" "/out/source/$src" > /work/gpgv.status ||
        die "the signature of $src does not verify"
    grep -q "VALIDSIG.* $PKG_SOURCE_SIGNER\$\|VALIDSIG $PKG_SOURCE_SIGNER " /work/gpgv.status ||
        die "the signature of $src is not by $PKG_SOURCE_SIGNER"
fi
if [ -n "${PKG_SOURCE_COMMIT:-}" ] && [ -f /recipe/keys/allowed_signers ]; then
    # The SSH signature of the tag: tag_check of scripts/pkglib.sh.
    # shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
    . /scripts/pkglib.sh
    git_fetch "$PKG_SOURCE_REPO" "$PKG_SOURCE_REF"
    tag_check "$PKG_SOURCE_REF" "$PKG_SOURCE_COMMIT" ""
    rm -rf /work/git
elif [ -n "${PKG_SOURCE_COMMIT:-}" ]; then
    got=$(retry git ls-remote "$PKG_SOURCE_REPO" "refs/tags/$PKG_SOURCE_REF^{}" "refs/tags/$PKG_SOURCE_REF" |
        awk -v t="refs/tags/$PKG_SOURCE_REF" '$2 == t "^{}" { p = $1 } $2 == t && p == "" { l = $1 } END { print (p != "" ? p : l) }')
    [ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
    say "$src: SHA-256 passes; $PKG_SOURCE_REF is $PKG_SOURCE_COMMIT"
else
    say "$src: SHA-256 passes (a source with no tag)"
fi

suffix=$PKG_RELEASE-linux-$PKG_ARCH
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w --mtime=@0 \
    -C /work/stage -cf - . | gzip -n -9 > "/out/dist/$PKG_NAME-$suffix.tar.gz"
{
    echo "# The files of $PKG_NAME $PKG_RELEASE: the static binaries of the release of upstream."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    for b in $(echo "$PKG_MIRROR_BINARIES" | tr , ' '); do
        printf 'bin/%s\t%s\t%s\t-\t%s\n' "$b" "$PKG_NAME" "$PKG_VERSION" "$src"
    done
} > "/out/dist/$PKG_NAME-$suffix.linked.txt"
{
    echo "# $PKG_NAME $PKG_RELEASE on linux-$PKG_ARCH: a mirror of the release of upstream."
    echo "$PKG_MIRROR_URL sha256:$PKG_MIRROR_SHA256"
    echo "$PKG_SOURCE_TARBALL sha256:$PKG_SOURCE_TARBALL_SHA256 (${PKG_SOURCE_REF:-$PKG_VERSION} ${PKG_SOURCE_COMMIT:-no tag})"
} > "/out/dist/$PKG_NAME-$suffix.components.txt"
[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
