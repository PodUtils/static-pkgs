#!/bin/sh
# Build the static git with git-remote-https in the pinned Alpine
# container (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* and DEP_* values of scripts/pkg.py
# env, PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source of each part, the same bytes on each host):
#   git-VERSION.tar.xz, git-VERSION.tar.sign   the tarball of git and its
#                                       signature (of the uncompressed tar)
#   DEP_*_ASSET (and its signature)     each [[dep]]: zlib, nghttp2, expat,
#                                       Mbed TLS, curl
# and /out/dist:
#   git-RELEASE-linux-ARCH.tar.gz       ./bin/git, ./libexec/git-core/,
#                                       ./share/git-core/templates/ (no
#                                       stub of a Perl or Python command)
#   git-RELEASE-linux-ARCH.linked.txt   each input file of the static links
#   git-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "git: $*"; }
die() { echo "git: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

# The value DEP_NAME_KEY of scripts/pkg.py env for the [[dep]] NAME and
# the key KEY (signature, signer).
dep_get() {
    v=DEP_$(echo "$1" | tr 'a-z-' 'A-Z_')_$(echo "$2" | tr 'a-z-' 'A-Z_')
    case $v in *[!A-Z0-9_]*) die "no variable $v" ;; esac
    eval "printf '%s\\n' \"\${$v:?}\""
}

# Check that the signature SIG of the file DATA is by the key SIGNER
# (keys/SIGNER.asc): the primary key, or a subkey of it, signs.
verify() {
    v_sig=$1 v_data=$2 v_signer=$3
    gpg --dearmor < "/recipe/keys/$v_signer.asc" > /work/signer.gpg
    gpgv --status-fd 1 --keyring /work/signer.gpg "$v_sig" "$v_data" > /work/gpgv.status ||
        die "the signature $v_sig of $v_data does not verify"
    awk -v k="$v_signer" '$1 == "[GNUPG:]" && $2 == "VALIDSIG" && $NF == k { ok = 1 } END { exit !ok }' \
        /work/gpgv.status || die "the signature $v_sig of $v_data is not by $v_signer"
    rm -f /work/signer.gpg
}

# Download URL to OUT and check its SHA-256.
download() {
    g_url=$1 g_sum=$2 g_out=$3
    retry curl -qfsSL --max-time 900 -o "$g_out" "$g_url"
    echo "$g_sum  $g_out" | sha256sum -c - > /dev/null || die "$g_url has another SHA-256 than $g_sum"
}

# Download the tarball of the dep NAME into /out/source and check its
# SHA-256. SIGNED "signed": download its signature too, and check it.
# Unpack the tarball into /work/src.
# The variables of each function have their own prefix: a shell function
# of POSIX sh has no local variables.
dep_source() {
    d_asset=$1 d_url=$2 d_sum=$3 d_name=$4 d_signed=$5
    download "$d_url" "$d_sum" "/out/source/$d_asset"
    if [ "$d_signed" = signed ]; then
        d_sigurl=$(dep_get "$d_name" signature)
        d_sig=/out/source/$(basename "$d_sigurl")
        retry curl -qfsSL --max-time 60 -o "$d_sig" "$d_sigurl"
        verify "$d_sig" "/out/source/$d_asset" "$(dep_get "$d_name" signer)"
        say "$d_asset: SHA-256 and the signature of $(dep_get "$d_name" signer) pass"
    else
        say "$d_asset: SHA-256 passes (upstream signs no tarball)"
    fi
    tar -xf "/out/source/$d_asset" -C /work/src
}

# The source asset of the dep NAME.
dep_asset() {
    case $1 in
        zlib) echo "$DEP_ZLIB_ASSET" ;;
        nghttp2) echo "$DEP_NGHTTP2_ASSET" ;;
        expat) echo "$DEP_EXPAT_ASSET" ;;
        mbedtls) echo "$DEP_MBEDTLS_ASSET" ;;
        curl) echo "$DEP_CURL_ASSET" ;;
        *) die "no source asset of the dep $1" ;;
    esac
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}" "${PKG_SOURCE_SIGNATURE:?}" "${PKG_SOURCE_SIGNER:?}"
: "${DEP_ZLIB_VERSION:?}" "${DEP_ZLIB_TARBALL:?}" "${DEP_ZLIB_TARBALL_SHA256:?}" "${DEP_ZLIB_ASSET:?}"
: "${DEP_NGHTTP2_VERSION:?}" "${DEP_NGHTTP2_TARBALL:?}" "${DEP_NGHTTP2_TARBALL_SHA256:?}" "${DEP_NGHTTP2_ASSET:?}"
: "${DEP_EXPAT_VERSION:?}" "${DEP_EXPAT_TARBALL:?}" "${DEP_EXPAT_TARBALL_SHA256:?}" "${DEP_EXPAT_ASSET:?}"
: "${DEP_MBEDTLS_VERSION:?}" "${DEP_MBEDTLS_TARBALL:?}" "${DEP_MBEDTLS_TARBALL_SHA256:?}" "${DEP_MBEDTLS_ASSET:?}"
: "${DEP_CURL_VERSION:?}" "${DEP_CURL_TARBALL:?}" "${DEP_CURL_TARBALL_SHA256:?}" "${DEP_CURL_ASSET:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The C toolchain. No library of Alpine but musl and the runtime of GCC
# is in the link. The tools of this script (python3 runs
# /scripts/link-inputs.py).
retry apk add gcc musl-dev make perl linux-headers pkgconf python3
retry apk add binutils bzip2 curl diffutils file git gpg gpgv gzip tar xz

src=/work/src
deps=/work/deps
name=$(basename "$PKG_SOURCE_TARBALL")
sig=$(basename "$PKG_SOURCE_SIGNATURE")
tree=$src/${name%.tar.xz}
mkdir -p "$src" "$deps" /work/maps /out/dist /out/source

# The tarball of git: its SHA-256, the signature of the uncompressed tar,
# and each file of the pinned commit in it with the same bytes.
download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$name"
retry curl -qfsSL --max-time 60 -o "/out/source/$sig" "$PKG_SOURCE_SIGNATURE"
xz -dc "/out/source/$name" > /work/git.tar
verify "/out/source/$sig" /work/git.tar "$PKG_SOURCE_SIGNER"
tar -xf /work/git.tar -C "$src"
rm -f /work/git.tar
[ -f "$tree/GIT-VERSION-GEN" ] || die "$name has no ${name%.tar.xz}/GIT-VERSION-GEN"
say "$name: SHA-256 and the signature of $PKG_SOURCE_SIGNER pass"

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
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it in $name has the same bytes ($(grep -c "^Only in $tree" /work/tree.diff || true) files only in the tarball)"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# zlib: the static archive only.
dep_source "$DEP_ZLIB_ASSET" "$DEP_ZLIB_TARBALL" "$DEP_ZLIB_TARBALL_SHA256" zlib signed
cd "$src/zlib-$DEP_ZLIB_VERSION"
# On s390x, contrib/crc32vx of zlib 1.4 names HWCAP_S390_VX, which musl
# names HWCAP_S390_VXRS (the same bit). Reproduce: build zlib 1.4 in the
# Alpine image of linux/s390x; crc32_vx.c stops at HWCAP_S390_VX.
z_cflags=-O2
[ "$PKG_ARCH" != s390x ] || z_cflags="$z_cflags -DHWCAP_S390_VX=HWCAP_S390_VXRS"
CFLAGS=$z_cflags ./configure --static --prefix="$deps/zlib"
make -j"$(nproc)"
make install
[ -f "$deps/zlib/lib/libz.a" ] || die "no static libz.a"

# nghttp2 (HTTP/2 of libcurl) and expat (git-http-push): the static
# libraries only.
dep_source "$DEP_NGHTTP2_ASSET" "$DEP_NGHTTP2_TARBALL" "$DEP_NGHTTP2_TARBALL_SHA256" nghttp2 signed
cd "$src/nghttp2-$DEP_NGHTTP2_VERSION"
./configure --prefix="$deps/nghttp2" --libdir="$deps/nghttp2/lib" --disable-shared --enable-static \
    --enable-lib-only CFLAGS="-O2 -fPIC"
make -j"$(nproc)"
make install
[ -f "$deps/nghttp2/lib/libnghttp2.a" ] || die "no static libnghttp2.a"
dep_source "$DEP_EXPAT_ASSET" "$DEP_EXPAT_TARBALL" "$DEP_EXPAT_TARBALL_SHA256" expat signed
cd "$src/expat-$DEP_EXPAT_VERSION"
./configure --prefix="$deps/expat" --libdir="$deps/expat/lib" --disable-shared --enable-static \
    --without-docbook --without-examples --without-tests CFLAGS="-O2 -fPIC"
make -j"$(nproc)"
make install
[ -f "$deps/expat/lib/libexpat.a" ] || die "no static libexpat.a"

# Mbed TLS: the static libraries, with the threads of POSIX. The build
# takes the generated files of the tarball (GEN_FILES empty).
dep_source "$DEP_MBEDTLS_ASSET" "$DEP_MBEDTLS_TARBALL" "$DEP_MBEDTLS_TARBALL_SHA256" mbedtls unsigned
cd "$src/mbedtls-$DEP_MBEDTLS_VERSION"
cfg=include/mbedtls/mbedtls_config.h
sed -i -e 's|^//#define MBEDTLS_THREADING_C$|#define MBEDTLS_THREADING_C|' \
    -e 's|^//#define MBEDTLS_THREADING_PTHREAD$|#define MBEDTLS_THREADING_PTHREAD|' "$cfg"
for d in MBEDTLS_THREADING_C MBEDTLS_THREADING_PTHREAD; do
    grep -qx "#define $d" "$cfg" || die "$cfg does not set $d"
done
make -C library -j"$(nproc)" GEN_FILES= libmbedcrypto.a libmbedx509.a libmbedtls.a
mkdir -p "$deps/mbedtls/lib" "$deps/mbedtls/include"
cp library/libmbedcrypto.a library/libmbedx509.a library/libmbedtls.a "$deps/mbedtls/lib/"
cp -R include/mbedtls include/psa "$deps/mbedtls/include/"

# curl: libcurl with Mbed TLS, zlib and nghttp2 (HTTP/2), and the protocols of git (HTTP,
# FTP, IMAP of git imap-send). The CA certificates: each file of the
# directory /etc/ssl/certs of the host (Mbed TLS reads each certificate
# of each file), or the file of GIT_SSL_CAINFO.
dep_source "$DEP_CURL_ASSET" "$DEP_CURL_TARBALL" "$DEP_CURL_TARBALL_SHA256" curl signed
cd "$src/curl-$DEP_CURL_VERSION"
./configure --prefix="$deps/curl" --disable-shared --enable-static --with-mbedtls="$deps/mbedtls" \
    --with-zlib="$deps/zlib" --without-ca-bundle --with-ca-path=/etc/ssl/certs \
    --with-nghttp2="$deps/nghttp2" --without-libpsl --without-brotli --without-zstd --without-nghttp3 \
    --without-ngtcp2 --without-libidn2 --without-librtmp --without-libssh2 --without-libssh \
    --without-libgsasl --disable-ldap --disable-ldaps --disable-rtsp --disable-dict \
    --disable-telnet --disable-tftp --disable-pop3 --disable-smtp --disable-gopher \
    --disable-mqtt --disable-smb --disable-manual --disable-docs CFLAGS=-O2
make -j"$(nproc)"
make install
[ -f "$deps/curl/lib/libcurl.a" ] || die "no static libcurl.a"
"$deps/curl/bin/curl-config" --ssl-backends | grep -q mbedTLS || die "libcurl has no mbedTLS"
"$deps/curl/bin/curl-config" --features | grep -qx HTTP2 || die "libcurl has no HTTP2"
cd /

# git: each program static, GNU ld writes the map of each link to
# /work/maps/OUTPUT.map. RUNTIME_PREFIX: git finds libexec/git-core and
# share/git-core relative to its binary. No Perl, Python, Tcl/Tk,
# gettext, Rust or OpenSSL (libcurl has the TLS); expat for git-http-push;
# NO_REGEX takes the regex of compat/ (musl has no REG_STARTEND).
set -- prefix=/usr gitexecdir=libexec/git-core template_dir=share/git-core/templates \
    sysconfdir=/etc RUNTIME_PREFIX=YesPlease NO_RUST=YesPlease NO_GETTEXT=YesPlease \
    NO_TCLTK=YesPlease NO_PERL=YesPlease NO_PYTHON=YesPlease EXPATDIR="$deps/expat" \
    NO_REGEX=YesPlease NO_OPENSSL=YesPlease SKIP_DASHED_BUILT_INS=YesPlease \
    ZLIB_PATH="$deps/zlib" CURLDIR="$deps/curl" CURL_CONFIG="$deps/curl/bin/curl-config" \
    CURL_LDFLAGS="-L$deps/mbedtls/lib -L$deps/nghttp2/lib -lcurl -lnghttp2 -lmbedtls -lmbedx509 -lmbedcrypto -lz" \
    CFLAGS=-O2 LDFLAGS="-static -Wl,-Map=/work/maps/" SHELL_PATH=/bin/sh
cd "$tree"
make -j"$(nproc)" "$@" all
make "$@" strip
make "$@" DESTDIR=/work/dst install
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
mkdir -p "$stage"
cp -a /work/dst/usr/bin /work/dst/usr/libexec "$stage/"
mkdir -p "$stage/share/git-core"
cp -a /work/dst/usr/share/git-core/templates "$stage/share/git-core/"
find /work/dst -mindepth 3 -maxdepth 3 | sort
# The stubs of the commands in Perl or Python (NO_PERL, NO_PYTHON): sh
# scripts that only write "git was built without support". Remove them
# (T-022): with no stub, git tells that the command is not a git command.
find "$stage/bin" "$stage/libexec" -type f | sort | while read -r f; do
    [ "$(head -c 2 "$f")" = '#!' ] || continue
    grep -qF 'fatal: git was built without support for' "$f" || continue
    [ "$(wc -l < "$f")" -le 5 ] || die "$f is not a stub"
    echo "$f"
done > /work/stubs.txt
[ -s /work/stubs.txt ] || die "no stub of a command in Perl or Python"
while read -r f; do
    say "remove the stub $f"
    rm -f "$f"
done < /work/stubs.txt
for p in bin/git-cvsserver libexec/git-core/git-svn libexec/git-core/git-send-email libexec/git-core/git-p4; do
    [ ! -e "$stage/$p" ] || die "$p stays"
done
for p in git-remote-https git-http-push; do
    [ -f "$stage/libexec/git-core/$p" ] || die "no libexec/git-core/$p"
done

# Each ELF file of the stage: static. Each one is a link of the build
# (one name of its hard links has a map), and the union of the maps
# gives linked.txt.
: > /work/elf.txt
: > /work/maps.txt
find "$stage" -type f | sort > /work/files.txt
while read -r f; do
    [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
    echo "$f" >> /work/elf.txt
    readelf -lW "$f" | grep -q 'Requesting program interpreter' && die "$f asks for a program interpreter"
    readelf -dW "$f" | grep -q '(NEEDED)' && die "$f has a NEEDED entry"
    inode=$(stat -c %i "$f")
    map=
    find "$stage" -inum "$inode" > /work/links.txt
    while read -r g; do
        b=$(basename "$g")
        if [ -f "/work/maps/$b.map" ]; then map=/work/maps/$b.map; fi
    done < /work/links.txt
    [ -n "$map" ] || die "$f has no map of its link"
    echo "$map" >> /work/maps.txt
done < /work/files.txt
say "$(wc -l < /work/elf.txt) static ELF files, $(sort -u /work/maps.txt | wc -l) links"
file "$stage/bin/git" "$stage/libexec/git-core/git-remote-http"
line=$("$stage/bin/git" --version)
[ "$line" = "git version $PKG_VERSION" ] || die "git reports '$line', not git version $PKG_VERSION"
"$stage/bin/git" --exec-path | grep -qx "$stage/libexec/git-core" ||
    die "git --exec-path is not $stage/libexec/git-core (RUNTIME_PREFIX)"
"$stage/libexec/git-core/git-remote-https" 2>&1 | grep -q 'remote-curl: usage' ||
    die "git-remote-https does not run"
"$stage/libexec/git-core/git-http-push" 2>&1 | grep -q 'usage: git http-push' ||
    die "git-http-push does not run"
grep -aq 'nghttp2/' "$stage/libexec/git-core/git-remote-https" || die "git-remote-https has no nghttp2"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/git-$suffix.tar.gz"
gzip -t "/out/dist/git-$suffix.tar.gz"

# Each input file of the links: owner git (the tree of the tarball),
# dep:NAME (/work/deps/NAME), apk:NAME (a package of Alpine).
apk list --installed > /work/apk.list
: > /work/inputs.txt
sort -u /work/maps.txt > /work/maps.sorted
while read -r map; do
    python3 -I /scripts/link-inputs.py "$map" "$tree" >> /work/inputs.txt
done < /work/maps.sorted
{
    echo "# The input files of the static links of: $(sed 's|.*/||; s|\.map$||' /work/maps.sorted | tr '\n' ' ')"
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    sort -u /work/inputs.txt | while read -r f; do
        case $f in
            "$tree"/*) printf '%s\tgit\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            "$deps"/*)
                d=${f#"$deps"/}
                d=${d%%/*}
                printf '%s\tdep:%s\t-\t-\t%s\n' "$f" "$d" "$(dep_asset "$d")"
                ;;
            *)
                pv=$(apk info -W "$f" 2> /dev/null | sed -n 's/.* is owned by //p')
                [ -n "$pv" ] || { echo "NO-OWNER $f"; continue; }
                pn=$(echo "$pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
                lic=$(awk -v p="$pv " 'index($0, p) == 1' /work/apk.list |
                    sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
                printf '%s\tapk:%s\t%s\t%s\t-\n' "$f" "$pn" "${pv#"$pn"-}" "${lic:-unknown}"
                ;;
        esac
    done
} > "/out/dist/git-$suffix.linked.txt"
if grep '^NO-OWNER ' "/out/dist/git-$suffix.linked.txt"; then
    die "an input of a link has no owner (above)"
fi
awk -F '\t' -v n="$name" '$2 == "git" && $5 != n { bad = 1 } END { exit bad }' "/out/dist/git-$suffix.linked.txt" ||
    die "a file of git in linked.txt has not the source asset $name"
for d in git dep:zlib dep:nghttp2 dep:expat dep:mbedtls dep:curl; do
    grep -q "	$d	" "/out/dist/git-$suffix.linked.txt" || die "linked.txt has no file of $d"
done

{
    echo "# The packages of Alpine in the build of git $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# git $PKG_SOURCE_REF $PKG_SOURCE_COMMIT; zlib $DEP_ZLIB_VERSION, nghttp2 $DEP_NGHTTP2_VERSION, expat $DEP_EXPAT_VERSION, Mbed TLS $DEP_MBEDTLS_VERSION, curl $DEP_CURL_VERSION. The libraries of the links: git-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/git-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
