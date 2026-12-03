#!/bin/sh
# Build the fully static erofs-utils in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* and DEP_* values of scripts/pkg.py
# env, PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   erofs-utils-VERSION.tar.xz          the git archive of the pinned commit
#   lz4-VERSION.tar.gz                  the release tarball of lz4
#   zstd-VERSION.tar.gz and .sig        the release tarball of zstd and its
#                                       signature
# and /out/dist (the assets of this host):
#   erofs-utils-RELEASE-linux-ARCH.tar.gz  ./bin/mkfs.erofs, ./bin/fsck.erofs,
#                                       ./bin/dump.erofs
#   erofs-utils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   erofs-utils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "erofs-utils: $*"; }
die() { echo "erofs-utils: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

# Check that the status lines of gpgv or gpg (file STATUS) have a VALIDSIG
# of the key SIGNER (the primary key, or a subkey of it).
validsig() {
    awk -v k="$2" '$1 == "[GNUPG:]" && $2 == "VALIDSIG" && ($3 == k || $NF == k) { ok = 1 } END { exit !ok }' "$1"
}

# Check the detached signature SIG of FILE by the key keys/SIGNER.asc.
verify() {
    gpg --dearmor < "/recipe/keys/$3.asc" > /work/signer.gpg
    gpgv --status-fd 1 --keyring /work/signer.gpg "$1" "$2" > /work/gpgv.status ||
        die "the signature $1 of $2 does not verify"
    validsig /work/gpgv.status "$3" || die "the signature $1 of $2 is not by $3"
    rm -f /work/signer.gpg
    say "$(basename "$2"): signature of $3 passes"
}

# Download URL to OUT and check its SHA-256.
download() {
    retry curl -qfsSL --max-time 900 -o "$3" "$1"
    echo "$2  $3" | sha256sum -c - > /dev/null || die "$1 has another SHA-256 than $2"
    say "$1: SHA-256 $2"
}

# The value DEP_NAME_KEY of scripts/pkg.py env for the [[dep]] NAME and
# the key KEY (signature, signer).
dep_get() {
    v=DEP_$(echo "$1" | tr 'a-z-' 'A-Z_')_$(echo "$2" | tr 'a-z-' 'A-Z_')
    case $v in *[!A-Z0-9_]*) die "no variable $v" ;; esac
    eval "printf '%s\\n' \"\${$v:?}\""
}

# Download the tarball of the dep NAME (URL, SHA256, ASSET), check it and,
# with SIGNED "signed", its signature, and extract it.
dep_source() {
    download "$2" "$3" "/out/source/$4"
    if [ "$5" = signed ]; then
        dsig_url=$(dep_get "$1" signature)
        dsig=$(basename "$dsig_url")
        retry curl -qfsSL --max-time 60 -o "/out/source/$dsig" "$dsig_url"
        verify "/out/source/$dsig" "/out/source/$4" "$(dep_get "$1" signer)"
    fi
    tar -xf "/out/source/$4" -C "$src"
    d=${4%.tar.?z}
    [ -d "$src/$d" ] || die "$4 has no $d/"
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}" "${PKG_SOURCE_SIGNER:?}"
: "${DEP_LZ4_VERSION:?}" "${DEP_LZ4_TARBALL:?}" "${DEP_LZ4_TARBALL_SHA256:?}" "${DEP_LZ4_ASSET:?}"
: "${DEP_ZSTD_VERSION:?}" "${DEP_ZSTD_TARBALL:?}" "${DEP_ZSTD_TARBALL_SHA256:?}" "${DEP_ZSTD_ASSET:?}"
: "${DEP_XZ_VERSION:?}" "${DEP_XZ_TARBALL:?}" "${DEP_XZ_TARBALL_SHA256:?}" "${DEP_XZ_ASSET:?}"
: "${DEP_ZLIB_VERSION:?}" "${DEP_ZLIB_TARBALL:?}" "${DEP_ZLIB_TARBALL_SHA256:?}" "${DEP_ZLIB_ASSET:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The build of erofs-utils, lz4 and zstd: a C compiler, make, pkgconf, the
# headers of Linux, and autoconf, automake and libtool (the commit has
# configure.ac, not configure). lz4 and zstd come from the pinned tarballs
# of [[dep]]; no other library of Alpine but musl and the runtime of GCC
# is in the link. python3 runs link-inputs.py.
retry apk add gcc make musl-dev linux-headers pkgconf autoconf automake libtool
retry apk add binutils curl file git gpg gpgv gzip python3 tar xz

src=/work/src
name=erofs-utils-$PKG_VERSION.tar.xz
tree=$src/erofs-utils-$PKG_VERSION
mkdir -p "$src" /work/maps /out/dist /out/source

# The tag: its signature by the key of the signer, and its commit. The
# source asset is the git archive of the commit (one thread of xz: the
# same bytes on each host), and the build compiles the files of the asset.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
[ "$(git -C /work/git cat-file -t "refs/tags/$PKG_SOURCE_REF")" = tag ] || die "$PKG_SOURCE_REF is not a signed tag object"
# The tag object is the signed text and then the signature (the form that
# git verify-tag gives to gpg).
git -C /work/git cat-file tag "refs/tags/$PKG_SOURCE_REF" > /work/tag.obj
sed '/^-----BEGIN PGP SIGNATURE-----$/,$d' /work/tag.obj > /work/tag.txt
sed -n '/^-----BEGIN PGP SIGNATURE-----$/,$p' /work/tag.obj > /work/tag.asc
[ -s /work/tag.asc ] || die "the tag $PKG_SOURCE_REF has no signature"
verify /work/tag.asc /work/tag.txt "$PKG_SOURCE_SIGNER"
sed -n 1p /work/tag.txt | grep -qx "object $PKG_SOURCE_COMMIT" || die "the signed tag does not name $PKG_SOURCE_COMMIT"
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; the signature of $PKG_SOURCE_SIGNER passes"
git -C /work/git archive --prefix="erofs-utils-$PKG_VERSION/" "$PKG_SOURCE_COMMIT" | xz -T1 -9 > "/out/source/$name"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git
tar -xJf "/out/source/$name" -C "$src"
[ "$(head -n1 "$tree/VERSION")" = "$PKG_VERSION" ] || die "the commit holds the version $(head -n1 "$tree/VERSION")"

dep_source lz4 "$DEP_LZ4_TARBALL" "$DEP_LZ4_TARBALL_SHA256" "$DEP_LZ4_ASSET" unsigned
dep_source zstd "$DEP_ZSTD_TARBALL" "$DEP_ZSTD_TARBALL_SHA256" "$DEP_ZSTD_ASSET" signed
dep_source xz "$DEP_XZ_TARBALL" "$DEP_XZ_TARBALL_SHA256" "$DEP_XZ_ASSET" signed
dep_source zlib "$DEP_ZLIB_TARBALL" "$DEP_ZLIB_TARBALL_SHA256" "$DEP_ZLIB_ASSET" signed

# lz4 and zstd: the static library, the headers and the file of
# pkg-config of lib/ only, in /work/deps/NAME.
make -C "$src/${DEP_LZ4_ASSET%.tar.gz}/lib" -j"$(nproc)" install \
    PREFIX=/work/deps/lz4 BUILD_SHARED=no
[ -f /work/deps/lz4/lib/liblz4.a ] || die "no static liblz4.a"
make -C "$src/${DEP_ZSTD_ASSET%.tar.gz}/lib" -j"$(nproc)" install-static install-includes install-pc \
    PREFIX=/work/deps/zstd
[ -f /work/deps/zstd/lib/libzstd.a ] || die "no static libzstd.a"
# liblzma only (no programs), and the static libz. On s390x, zlib 1.4
# names HWCAP_S390_VX, which musl names HWCAP_S390_VXRS (pkgs/git).
(cd "$src/xz-$DEP_XZ_VERSION" && ./configure --prefix=/work/deps/xz --libdir=/work/deps/xz/lib \
    --disable-shared --enable-static --disable-xz --disable-xzdec --disable-lzmadec \
    --disable-lzmainfo --disable-lzma-links --disable-scripts --disable-doc --disable-nls &&
    make -j"$(nproc)" && make install)
[ -f /work/deps/xz/lib/liblzma.a ] || die "no static liblzma.a"
z_cflags=-O2
[ "$PKG_ARCH" != s390x ] || z_cflags="$z_cflags -DHWCAP_S390_VX=HWCAP_S390_VXRS"
(cd "$src/zlib-$DEP_ZLIB_VERSION" && CFLAGS=$z_cflags ./configure --static --prefix=/work/deps/zlib \
    --libdir=/work/deps/zlib/lib && make -j"$(nproc)" && make install)
[ -f /work/deps/zlib/lib/libz.a ] || die "no static libz.a"
for d in lz4 zstd xz zlib; do
    [ ! -d "/work/deps/$d/lib64" ] || die "$d installs to lib64"
done

# erofs-utils: lz4 and zstd by pkg-config, liblzma by its directories,
# zlib by CPPFLAGS and LDFLAGS (lib/ does not take the flags of
# pkg-config for zlib); no selinux, no uuid (mkfs makes the UUID from
# getrandom), no FUSE, and no other library. libtool
# links each program with -all-static. GNU ld writes the map of the link
# of each program to /work/maps/PROGRAM.map.
export PKG_CONFIG_PATH=/work/deps/lz4/lib/pkgconfig:/work/deps/zstd/lib/pkgconfig:/work/deps/xz/lib/pkgconfig:/work/deps/zlib/lib/pkgconfig
cd "$tree"
autoreconf -fi
./configure --disable-fuse --without-selinux --without-uuid --enable-lz4 --with-libzstd \
    --enable-lzma --with-liblzma-incdir=/work/deps/xz/include --with-liblzma-libdir=/work/deps/xz/lib \
    --with-zlib --without-libdeflate --without-xxhash --without-libcurl \
    --without-openssl --without-libxml2 --without-json-c --without-libnl3 --without-qpl \
    CPPFLAGS=-I/work/deps/zlib/include LDFLAGS="-static -L/work/deps/zlib/lib"
grep -q '^#define LZ4_ENABLED 1' config.h || die "configure did not enable lz4"
grep -q '^#define HAVE_LIBZSTD 1' config.h || die "configure did not enable zstd"
grep -q '^#define HAVE_LIBLZMA 1' config.h || die "configure did not enable lzma"
grep -q '^#define HAVE_ZLIB 1' config.h || die "configure did not enable zlib"
if grep -q '^#define HAVE_LIBSELINUX 1' config.h; then die "configure enabled selinux"; fi
make -j"$(nproc)" LDFLAGS="-all-static -Wl,-Map=/work/maps/"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
mkdir -p "$stage/bin"
for p in mkfs fsck dump; do
    bin=$stage/bin/$p.erofs
    [ -x "$tree/$p/$p.erofs" ] || die "no $p.erofs"
    [ -f "/work/maps/$p.erofs.map" ] || die "no map of the link of $p.erofs"
    cp "$tree/$p/$p.erofs" "$bin"
    chmod 0755 "$bin"
    strip "$bin"
    readelf -lW "$bin" | grep -q 'Requesting program interpreter' && die "$p.erofs asks for a program interpreter"
    readelf -dW "$bin" | grep -q '(NEEDED)' && die "$p.erofs has a NEEDED entry"
    file "$bin"
    line=$("$bin" -V 2>&1 | head -n1)
    echo "$line" | grep -q "erofs-utils) $PKG_VERSION\$" || die "$p.erofs reports '$line', not erofs-utils $PKG_VERSION"
    say "$line"
done
"$stage/bin/mkfs.erofs" --help 2>&1 | grep -q lz4 || die "mkfs.erofs has no lz4"
"$stage/bin/mkfs.erofs" --help 2>&1 | grep -q zstd || die "mkfs.erofs has no zstd"
"$stage/bin/mkfs.erofs" --help 2>&1 | grep -q lzma || die "mkfs.erofs has no lzma"
"$stage/bin/mkfs.erofs" --help 2>&1 | grep -q deflate || die "mkfs.erofs has no deflate"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/erofs-utils-$suffix.tar.gz"
gzip -t "/out/dist/erofs-utils-$suffix.tar.gz"

# Each input file of the links of the three programs: its owner
# (erofs-utils: the tree of the source asset; dep:NAME: /work/deps/NAME;
# apk:NAME: a package of Alpine), its version, its licence and its source
# asset (scripts/pkg.py linked checks it).
apk list --installed > /work/apk.list
for p in mkfs fsck dump; do
    python3 -I /scripts/link-inputs.py "/work/maps/$p.erofs.map" "$tree/$p"
done | sort -u > /work/inputs.txt
{
    echo "# The input files of the static links of mkfs.erofs, fsck.erofs and dump.erofs."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            "$tree"/*) printf '%s\terofs-utils\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            /work/deps/lz4/*) printf '%s\tdep:lz4\t%s\t-\t%s\n' "$f" "$DEP_LZ4_VERSION" "$DEP_LZ4_ASSET" ;;
            /work/deps/zstd/*) printf '%s\tdep:zstd\t%s\t-\t%s\n' "$f" "$DEP_ZSTD_VERSION" "$DEP_ZSTD_ASSET" ;;
            /work/deps/xz/*) printf '%s\tdep:xz\t%s\t-\t%s\n' "$f" "$DEP_XZ_VERSION" "$DEP_XZ_ASSET" ;;
            /work/deps/zlib/*) printf '%s\tdep:zlib\t%s\t-\t%s\n' "$f" "$DEP_ZLIB_VERSION" "$DEP_ZLIB_ASSET" ;;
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
} > "/out/dist/erofs-utils-$suffix.linked.txt"
for o in erofs-utils dep:lz4 dep:zstd dep:xz dep:zlib; do
    grep -q "	$o	" "/out/dist/erofs-utils-$suffix.linked.txt" || die "linked.txt has no file of $o"
done
cat "/out/dist/erofs-utils-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of erofs-utils $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# erofs-utils $PKG_SOURCE_REF $PKG_SOURCE_COMMIT, lz4 $DEP_LZ4_VERSION, zstd $DEP_ZSTD_VERSION, xz $DEP_XZ_VERSION, zlib $DEP_ZLIB_VERSION."
    echo "# The libraries of the link: erofs-utils-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/erofs-utils-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
