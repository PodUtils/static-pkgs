# The common functions of the build of a package of T-016. The build.sh
# of the package sources this file (. /scripts/pkglib.sh) in the pinned
# Alpine container that scripts/build.sh starts (scripts/ is at /scripts).
#
# In: the PKG_* and DEP_* values of scripts/pkg.py env, /recipe/keys/.
# The functions set: src (/work/src, the unpacked sources), deps
# (/work/deps/NAME, the static libraries of each [[dep]]), tree (the
# source tree of the package), SOURCE_DATE_EPOCH, PKG_CONFIG_PATH,
# CPPFLAGS and LDFLAGS of the deps.
# Each function gives its variables a prefix (POSIX sh has no local).
say() { echo "$PKG_NAME: $*"; }
die() { echo "$PKG_NAME: $*" >&2; exit 1; }
# Run a command again after a failure of the network: 5 times at most.
retry() {
    r_n=1
    until "$@"; do
        [ "$r_n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((r_n * 10))
        r_n=$((r_n + 1))
    done
}

val() { # The value of the variable NAME.
    case $1 in *[!A-Za-z0-9_]*) die "no variable $1" ;; esac
    eval "printf '%s\\n' \"\${$1:-}\""
}

# The value DEP_NAME_KEY of scripts/pkg.py env (empty when not set).
dep_get() {
    val "DEP_$(echo "$1" | tr 'a-z-' 'A-Z_')_$(echo "$2" | tr 'a-z-' 'A-Z_')"
}

# Check that the status lines STATUS of gpgv have a VALIDSIG of the key
# SIGNER (the primary key, or a subkey of it).
validsig() {
    awk -v k="$2" '$1 == "[GNUPG:]" && $2 == "VALIDSIG" && ($3 == k || $NF == k) { ok = 1 } END { exit !ok }' "$1"
}

# Check the detached signature SIG of FILE by keys/SIGNER.asc. When the
# signature signs the uncompressed tar (kernel.org), check that.
verify() {
    v_sig=$1 v_data=$2 v_signer=$3
    gpg --dearmor < "/recipe/keys/$v_signer.asc" > /work/signer.gpg
    if gpgv --status-fd 1 --keyring /work/signer.gpg "$v_sig" "$v_data" > /work/gpgv.status 2> /dev/null &&
        validsig /work/gpgv.status "$v_signer"; then
        say "$(basename "$v_data"): the signature of $v_signer passes"
        return 0
    fi
    case $v_data in
        *.gz) gzip -dc "$v_data" > /work/plain.tar ;;
        *.xz) xz -dc "$v_data" > /work/plain.tar ;;
        *.bz2) bzip2 -dc "$v_data" > /work/plain.tar ;;
        *.zst) zstd -qdc "$v_data" > /work/plain.tar ;;
        *) die "the signature $v_sig of $v_data does not verify" ;;
    esac
    gpgv --status-fd 1 --keyring /work/signer.gpg "$v_sig" /work/plain.tar > /work/gpgv.status ||
        die "the signature $v_sig of $v_data does not verify"
    validsig /work/gpgv.status "$v_signer" || die "the signature $v_sig of $v_data is not by $v_signer"
    rm -f /work/plain.tar
    say "$(basename "$v_data"): the signature of $v_signer (of the uncompressed tar) passes"
}

download() { # Download URL to OUT and check its SHA-256.
    retry curl -qfsSL --max-time 900 -o "$3" "$1"
    echo "$2  $3" | sha256sum -c - > /dev/null || die "$1 has another SHA-256 than $2"
    say "$(basename "$3"): SHA-256 $2 passes"
}

# Unpack the archive FILE into DIR; print its one top directory.
unpack() {
    u_top=$(tar -tf "$1" | sed -n '1{s|^\./||;s|/.*||;p;}')
    [ -n "$u_top" ] || die "$1 has no top directory"
    tar -xf "$1" -C "$2"
    [ -d "$2/$u_top" ] || die "$1 has no directory $u_top/"
    aux_update "$2/$u_top" >&2
    echo "$u_top"
}

# Check the tag of the git repository /work/git: the tag REF is the
# commit COMMIT and, with a SIGNER, a tag object signed by the SIGNER.
tag_check() {
    t_ref=$1 t_commit=$2 t_signer=$3
    t_got=$(git -C /work/git rev-parse "refs/tags/$t_ref^{commit}")
    [ "$t_got" = "$t_commit" ] || die "$t_ref is the commit $t_got, not the pin $t_commit"
    [ -n "$t_signer" ] || return 0
    [ "$(git -C /work/git cat-file -t "refs/tags/$t_ref")" = tag ] || die "$t_ref is not a signed tag object"
    git -C /work/git cat-file tag "refs/tags/$t_ref" > /work/tag.obj
    sed '/^-----BEGIN PGP SIGNATURE-----$/,$d' /work/tag.obj > /work/tag.txt
    sed -n '/^-----BEGIN PGP SIGNATURE-----$/,$p' /work/tag.obj > /work/tag.asc
    [ -s /work/tag.asc ] || die "the tag $t_ref has no signature"
    sed -n 1p /work/tag.txt | grep -qx "object $t_commit" || die "the signed tag does not name $t_commit"
    verify /work/tag.asc /work/tag.txt "$t_signer"
}

# Fetch the tag REF of the git repository REPO into /work/git. A fetch
# that hangs stops after 15 minutes, and retry runs it again.
git_fetch() {
    rm -rf /work/git
    git init -q /work/git
    git -C /work/git remote add origin "$1"
    retry timeout 900 git -C /work/git fetch -q --depth=1 origin "refs/tags/$2:refs/tags/$2"
}

# The source of the package ([source]): the tarball of upstream (its
# SHA-256, its signature or the signed file of sums), the tag at the
# pinned commit, and each file of the commit in the tarball with the same
# bytes. TREE_DIFF_OK: an extended regular expression of the files that
# can differ (the build.sh gives the reason); TREE_SUBDIR: the directory of
# the commit that the tarball holds. With no tarball, the source
# asset NAME-VERSION.tar.xz is the git archive of the commit.
pkg_source() {
    if [ -z "${PKG_SOURCE_COMMIT:-}" ]; then pkg_source_tarball; return 0; fi
    git_fetch "$PKG_SOURCE_REPO" "$PKG_SOURCE_REF"
    tag_check "$PKG_SOURCE_REF" "$PKG_SOURCE_COMMIT" "$( [ -z "${PKG_SOURCE_SIGNATURE:-}" ] && echo "${PKG_SOURCE_SIGNER:-}")"
    SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
    export SOURCE_DATE_EPOCH
    if [ -z "${PKG_SOURCE_TARBALL:-}" ]; then
        s_name=$PKG_NAME-$PKG_VERSION.tar.xz
        git -C /work/git archive --prefix="$PKG_NAME-$PKG_VERSION/" "$PKG_SOURCE_COMMIT" |
            xz -T1 -9 > "/out/source/$s_name"
        tree=$src/$(unpack "/out/source/$s_name" "$src")
        say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; the source asset is its git archive"
        rm -rf /work/git
        return 0
    fi
    s_name=$(basename "$PKG_SOURCE_TARBALL")
    download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$s_name"
    if [ -n "${PKG_SOURCE_SUMS:-}" ]; then
        s_sums=/out/source/$(basename "$PKG_SOURCE_SUMS")
        retry curl -qfsSL --max-time 60 -o "$s_sums" "$PKG_SOURCE_SUMS"
        retry curl -qfsSL --max-time 60 -o "/out/source/$(basename "$PKG_SOURCE_SIGNATURE")" "$PKG_SOURCE_SIGNATURE"
        verify "/out/source/$(basename "$PKG_SOURCE_SIGNATURE")" "$s_sums" "$PKG_SOURCE_SIGNER"
        awk -v s="$PKG_SOURCE_TARBALL_SHA256" -v n="$s_name" '$1 == s && ($2 == n || $2 == "*" n) { ok = 1 } END { exit !ok }' \
            "$s_sums" || die "$(basename "$s_sums") does not give $PKG_SOURCE_TARBALL_SHA256 for $s_name"
    elif [ -n "${PKG_SOURCE_SIGNATURE:-}" ]; then
        retry curl -qfsSL --max-time 60 -o "/out/source/$(basename "$PKG_SOURCE_SIGNATURE")" "$PKG_SOURCE_SIGNATURE"
        verify "/out/source/$(basename "$PKG_SOURCE_SIGNATURE")" "/out/source/$s_name" "$PKG_SOURCE_SIGNER"
    fi
    tree=$src/$(unpack "/out/source/$s_name" "$src")
    mkdir -p /work/tree
    git -C /work/git archive "$PKG_SOURCE_COMMIT${TREE_SUBDIR:+:$TREE_SUBDIR}" | tar -x -C /work/tree
    s_rc=0
    diff -rq --no-dereference /work/tree "$tree" > /work/tree.diff || s_rc=$?
    [ "$s_rc" -le 1 ] || die "diff of the commit and the tarball failed with exit $s_rc"
    grep -v '^Only in ' /work/tree.diff | sed "s|^Files /work/tree/\(.*\) and .* differ$|\1|" > /work/tree.bad || true
    if [ -n "${TREE_DIFF_OK:-}" ]; then
        grep -Ev "^($TREE_DIFF_OK)\$" /work/tree.bad > /work/tree.bad2 || true
        mv /work/tree.bad2 /work/tree.bad
    fi
    if [ -s /work/tree.bad ]; then
        cat /work/tree.bad >&2
        die "the tarball and the commit $PKG_SOURCE_COMMIT differ (above)"
    fi
    say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it is in $s_name with the same bytes (but ${TREE_DIFF_OK:-none})"
    rm -rf /work/git /work/tree
}

# Download the file of the [[dep]] NAME (a tarball or a patch) to
# /out/source and check its SHA-256 and, when signed, its signature.
dep_fetch() {
    f_asset=$(dep_get "$1" asset)
    download "$(dep_get "$1" tarball)" "$(dep_get "$1" tarball-sha256)" "/out/source/$f_asset"
    f_sigurl=$(dep_get "$1" signature)
    if [ -n "$f_sigurl" ]; then
        retry curl -qfsSL --max-time 60 -o "/out/source/$(basename "$f_sigurl")" "$f_sigurl"
        verify "/out/source/$(basename "$f_sigurl")" "/out/source/$f_asset" "$(dep_get "$1" signer)"
    fi
}

# The source of the [[dep]] NAME: its tarball (SHA-256 and, when signed,
# its signature) or the git archive of its pinned commit (signed tag when
# it has a signer). It is unpacked in $src; dir is its directory.
dep_source() {
    d_name=$1
    d_asset=$(dep_get "$d_name" asset)
    d_tar=$(dep_get "$d_name" tarball)
    if [ -n "$d_tar" ]; then
        dep_fetch "$d_name"
    else
        git_fetch "$(dep_get "$d_name" repo)" "$(dep_get "$d_name" ref)"
        tag_check "$(dep_get "$d_name" ref)" "$(dep_get "$d_name" commit)" "$(dep_get "$d_name" signer)"
        git -C /work/git archive --prefix="$d_name-$(dep_get "$d_name" version)/" "$(dep_get "$d_name" commit)" |
            xz -T1 -9 > "/out/source/$d_asset"
        rm -rf /work/git
    fi
    dir=$src/$(unpack "/out/source/$d_asset" "$src")
}

ac_fail() { # Show the end of config.log of this directory and stop.
    [ ! -f config.log ] || tail -n 80 config.log >&2
    die "configure failed in $(pwd)"
}

# Add the prefix /work/deps/NAME to the paths of the next builds.
dep_use() {
    PKG_CONFIG_PATH=$deps/$1/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}
    CPPFLAGS="-I$deps/$1/include${CPPFLAGS:+ $CPPFLAGS}"
    LDFLAGS="-L$deps/$1/lib${LDFLAGS:+ $LDFLAGS}"
    export PKG_CONFIG_PATH CPPFLAGS LDFLAGS
}

# Build the [[dep]] NAME with configure into /work/deps/NAME (static only).
dep_ac() {
    a_name=$1
    shift
    dep_source "$a_name"
    cd "$dir" || die "no directory $dir"
    ./configure --prefix="$deps/$a_name" --libdir="$deps/$a_name/lib" --disable-shared --enable-static "$@"
    make -j"$(nproc)"
    make install
    dep_use "$a_name"
    cd / || die "no directory /"
}

# Build the [[dep]] NAME with cmake into /work/deps/NAME (static only).
dep_cmake() {
    c_name=$1
    shift
    dep_source "$c_name"
    cmake -S "$dir" -B "/work/build-$c_name" -G Ninja -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$deps/$c_name" -DCMAKE_INSTALL_LIBDIR=lib \
        -DBUILD_SHARED_LIBS=OFF -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        -DCMAKE_PREFIX_PATH="$(echo "${PKG_CONFIG_PATH:-}" | sed 's|/lib/pkgconfig||g; s|:|;|g')" "$@"
    cmake --build "/work/build-$c_name" -j"$(nproc)"
    cmake --install "/work/build-$c_name"
    dep_use "$c_name"
}

# The libraries that several packages share: each one the same way (the
# cache reuses it). zlib 1.4 on s390x names HWCAP_S390_VX; musl names it
# HWCAP_S390_VXRS (reproduce: crc32_vx.c in the Alpine image of s390x).
dep_zlib() {
    dep_source zlib
    cd "$dir" || die "no directory $dir"
    z_cf="-O2 -fPIC"
    [ "$PKG_ARCH" != s390x ] || z_cf="$z_cf -DHWCAP_S390_VX=HWCAP_S390_VXRS"
    CFLAGS=$z_cf ./configure --static --prefix="$deps/zlib"
    make -j"$(nproc)"
    make install
    dep_use zlib
    cd / || die "no directory /"
}
# The target of Configure of OpenSSL for the machine of the host.
openssl_target() {
    case $(uname -m) in
        x86_64 | aarch64 | ppc64le) echo "linux-$(uname -m)" ;;
        i?86) echo linux-x86 ;;
        armv*) echo linux-armv4 ;;
        riscv64 | s390x | loongarch64) echo "linux64-$(uname -m)" ;;
        *) die "no target of OpenSSL for $(uname -m)" ;;
    esac
}
# OpenSSL: static libraries, the providers (default, legacy) in libcrypto
# (no-module), the configuration and CA files of /etc/ssl (OPENSSLDIR).
dep_openssl() {
    dep_source openssl
    cd "$dir" || die "no directory $dir"
    ./Configure --prefix="$deps/openssl" --libdir=lib --openssldir=/etc/ssl no-shared no-tests \
        no-docs no-module enable-ktls "$(openssl_target)" "$@"
    make -j"$(nproc)"
    make install_sw
    dep_use openssl
    cd / || die "no directory /"
}
dep_zstd() {
    dep_source zstd
    make -C "$dir/lib" -j"$(nproc)" install-static install-includes install-pc \
        PREFIX="$deps/zstd" LIBDIR="$deps/zstd/lib" CFLAGS="-O2 -fPIC"
    dep_use zstd
}
dep_lz4() {
    dep_source lz4
    make -C "$dir/lib" -j"$(nproc)" install PREFIX="$deps/lz4" BUILD_SHARED=no CFLAGS="-O2 -fPIC"
    dep_use lz4
}
dep_xz() { dep_ac xz --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo \
    --disable-scripts --disable-doc --disable-nls CFLAGS="-O2 -fPIC"; }
dep_bzip2() {
    dep_source bzip2
    make -C "$dir" -j"$(nproc)" libbz2.a CFLAGS="-O2 -fPIC -D_FILE_OFFSET_BITS=64"
    mkdir -p "$deps/bzip2/lib" "$deps/bzip2/include"
    cp "$dir/libbz2.a" "$deps/bzip2/lib/"
    cp "$dir/bzlib.h" "$deps/bzip2/include/"
    dep_use bzip2
}
# libcap: the static library libcap.a, its headers and libcap.pc.
dep_libcap() {
    dep_source libcap
    make -C "$dir/libcap" -j"$(nproc)" SHARED=no PAM_CAP=no GOLANG=no RAISE_SETFCAP=no \
        prefix="$deps/libcap" lib=lib COPTS="-O2 -fPIC" install
    dep_use libcap
}
# expat: the static library, its headers and expat.pc.
dep_expat() { dep_ac expat --without-docbook --without-examples --without-tests CFLAGS="-O2 -fPIC"; }
# pcre2: the static libpcre2-8 with the JIT, its headers and its files
# of pkg-config.
dep_pcre2() { dep_ac pcre2 --enable-jit --disable-pcre2grep-libz --disable-pcre2grep-libbz2 CFLAGS="-O2 -fPIC"; }
# gmp: no code for the CPU of the build host (--build: generic; --enable-fat
# on x86; under qemu, config.guess finds a new CPU that as refuses), PIC
# assembly for the static-pie link of Alpine (--with-pic; armv7: "read-only
# segment has dynamic relocations"). GMP 6.3.0 needs gnu17.
dep_gmp() {
    retry apk add m4
    dep_ac gmp --build="$(gcc -dumpmachine)" --enable-fat --with-pic CFLAGS="-O2 -fPIC -std=gnu17"
}
# libcap-ng: the static library, its header and libcap-ng.pc. Its git
# archive has no configure and no NEWS: touch and autoreconf make them.
dep_libcap_ng() {
    dep_source libcap-ng
    cd "$dir" || die "no directory $dir"
    touch NEWS README AUTHORS ChangeLog
    autoreconf -fi
    ./configure --prefix="$deps/libcap-ng" --libdir="$deps/libcap-ng/lib" --disable-shared \
        --enable-static --without-python3 CFLAGS="-O2 -fPIC"
    make -C src -j"$(nproc)"
    make -C src install
    p_pc=$(find . -name libcap-ng.pc | head -n1)
    [ -n "$p_pc" ] || die "libcap-ng has no libcap-ng.pc"
    install -D -m 0644 "$p_pc" "$deps/libcap-ng/lib/pkgconfig/libcap-ng.pc"
    dep_use libcap-ng
    cd / || die "no directory /"
}
# attr and acl: the static libraries libattr and libacl, their headers
# and their files of pkg-config. acl needs attr.
dep_attr() { dep_ac attr --disable-nls CFLAGS="-O2 -fPIC"; }
dep_acl() { dep_ac acl --disable-nls CFLAGS="-O2 -fPIC"; }
# libmnl: the static library, its headers and libmnl.pc.
dep_libmnl() { dep_ac libmnl CFLAGS="-O2 -fPIC"; }

# ncurses: wide characters, the terminfo library apart (libtinfow), the
# usual terminfo directories of Linux, no programs. The entries of the
# common terminals are in the library (fallbacks): a host with no
# terminfo database works. The first build makes tic and infocmp of the
# same source for the fallbacks. The names libncurses.a, libtinfo.a and
# libcurses.a link to the wide libraries.
NC_FALLBACKS=xterm-256color,xterm,screen-256color,screen,tmux-256color,tmux,linux,vt100,vt220,ansi,dumb,alacritty,kitty,foot,wezterm,st-256color,ghostty
dep_ncurses() {
    dep_source ncurses
    set -- --without-cxx --without-cxx-binding --without-ada --without-manpages --without-tests \
        --without-debug --with-termlib --enable-widec --disable-db-install \
        --with-default-terminfo-dir=/usr/share/terminfo \
        --with-terminfo-dirs=/etc/terminfo:/lib/terminfo:/usr/share/terminfo:/usr/lib/terminfo
    mkdir -p /work/build-nctools /work/build-ncurses
    cd /work/build-nctools || die "no directory /work/build-nctools"
    "$dir/configure" --prefix=/work/nctools --without-shared "$@"
    make -j"$(nproc)"
    cd /work/build-ncurses || die "no directory /work/build-ncurses"
    "$dir/configure" --prefix="$deps/ncurses" --without-shared --with-normal --without-progs \
        --enable-pc-files --with-pkg-config-libdir="$deps/ncurses/lib/pkgconfig" "$@" \
        --with-fallbacks="$NC_FALLBACKS" --with-tic-path=/work/build-nctools/progs/tic \
        --with-infocmp-path=/work/build-nctools/progs/infocmp
    make -j"$(nproc)"
    make install
    ln -sf libncursesw.a "$deps/ncurses/lib/libncurses.a"
    ln -sf libncursesw.a "$deps/ncurses/lib/libcurses.a"
    ln -sf libtinfow.a "$deps/ncurses/lib/libtinfo.a"
    ln -sf ncursesw.pc "$deps/ncurses/lib/pkgconfig/ncurses.pc"
    ln -sf tinfow.pc "$deps/ncurses/lib/pkgconfig/tinfo.pc"
    dep_use ncurses
    CPPFLAGS="$CPPFLAGS -I$deps/ncurses/include/ncursesw"
    cd / || die "no directory /"
}

# Write the archive /out/dist/PART-RELEASE-linux-ARCH.tar.gz of the
# directory STAGE.
pack() {
    tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
        --mtime="@$SOURCE_DATE_EPOCH" -C "$2" -cf - . | gzip -n -9 > "/out/dist/$1-$PKG_RELEASE-linux-$PKG_ARCH.tar.gz"
    gzip -t "/out/dist/$1-$PKG_RELEASE-linux-$PKG_ARCH.tar.gz"
}

# The directory of the link of the map MAP: a relative name of a LOAD
# line is relative to it. It is the directory of $tree or /work/build in
# which each relative name of the map is a file.
map_base() {
    sed -n 's/^LOAD \([^/].*\)$/\1/p' "$1" | grep -v '^linker stubs$' > /work/rel.txt
    b_rel=$(grep -v '^\.\./' /work/rel.txt | head -n1)
    b_rel=${b_rel#./}
    if [ -z "$b_rel" ]; then
        echo "$tree"
        return 0
    fi
    find "$tree" /work/build -path "*/$b_rel" -type f 2> /dev/null > /work/hits.txt || true
    while read -r b_hit; do
        b_dir=${b_hit%/"$b_rel"}
        b_ok=1
        while read -r b_f; do
            [ -f "$b_dir/$b_f" ] || { b_ok=0; break; }
        done < /work/rel.txt
        if [ "$b_ok" = 1 ]; then
            echo "$b_dir"
            return 0
        fi
    done < /work/hits.txt
    die "no directory of $tree or /work/build has each file of the map $1"
}

# Write /out/dist/NAME-RELEASE-linux-ARCH.linked.txt from the maps of GNU
# ld (/work/maps/OUTPUT.map) of each ELF file of /work/stage (one name of
# its hard links has a map): each input file of the links, its owner (the package:
# a file of $tree or of /work/build; dep:NAME: a file of /work/deps/NAME
# or /work/src of the dep; apk:NAME: a package of Alpine), its version,
# its licence and its source asset. The words: the owners that must be
# in it.
linked() {
    l_out=/out/dist/$PKG_NAME-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt
    l_asset=$PKG_NAME-$PKG_VERSION.tar.xz
    [ -z "${PKG_SOURCE_TARBALL:-}" ] || l_asset=$(basename "$PKG_SOURCE_TARBALL")
    apk list --installed > /work/apk.list
    : > /work/inputs.txt
    : > /work/links.txt
    find /work/stage -type f | sort > /work/files.txt
    while read -r l_f; do
        [ "$(head -c 4 "$l_f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
        l_map=
        find /work/stage -inum "$(stat -c %i "$l_f")" > /work/names.txt
        while read -r l_g; do
            [ ! -f "/work/maps/${l_g##*/}.map" ] || l_map=/work/maps/${l_g##*/}.map
        done < /work/names.txt
        [ -n "$l_map" ] || die "$l_f has no map of its link in /work/maps"
        grep -qxF "$l_map" /work/links.txt && continue
        echo "$l_map" >> /work/links.txt
        python3 -I /scripts/link-inputs.py "$l_map" "$(map_base "$l_map")" >> /work/inputs.txt
    done < /work/files.txt
    {
        echo "# The input files of the static links of: $(sed 's|.*/||; s/\.map$//' /work/links.txt | tr '\n' ' ')"
        echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
        sort -u /work/inputs.txt | while read -r l_f; do
            case $l_f in
                "$tree"/* | /work/build/*) printf '%s\t%s\t%s\t-\t%s\n' "$l_f" "$PKG_NAME" "$PKG_VERSION" "$l_asset" ;;
                "$deps"/* | /work/build-*)
                    l_d=${l_f#"$deps"/}
                    l_d=${l_d#/work/build-}
                    l_d=${l_d%%/*}
                    printf '%s\tdep:%s\t%s\t-\t%s\n' "$l_f" "$l_d" "$(dep_get "$l_d" version)" "$(dep_get "$l_d" asset)"
                    ;;
                *)
                    l_pv=$(apk info -W "$l_f" 2> /dev/null | sed -n 's/.* is owned by //p')
                    [ -n "$l_pv" ] || { echo "NO-OWNER $l_f"; continue; }
                    l_pn=$(echo "$l_pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
                    l_lic=$(awk -v p="$l_pv " 'index($0, p) == 1' /work/apk.list |
                        sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
                    printf '%s\tapk:%s\t%s\t%s\t-\n' "$l_f" "$l_pn" "${l_pv#"$l_pn"-}" "${l_lic:-unknown}"
                    ;;
            esac
        done
    } > "$l_out"
    if grep '^NO-OWNER ' "$l_out"; then die "an input of a link has no owner (above)"; fi
    for l_o in "$PKG_NAME" "$@"; do
        grep -q "	$l_o	" "$l_out" || die "linked.txt has no file of $l_o"
    done
    say "linked.txt: $(grep -vc '^#' "$l_out") input files"
}

# Write /out/dist/NAME-RELEASE-linux-ARCH.components.txt (the packages of
# Alpine of the build) and give /out to the owner of the build.
finish() {
    {
        echo "# The packages of Alpine in the build of $PKG_NAME $PKG_RELEASE on linux-$PKG_ARCH."
        echo "# $PKG_NAME ${PKG_SOURCE_REF:-$PKG_VERSION} ${PKG_SOURCE_COMMIT:-${PKG_SOURCE_TARBALL_SHA256:-}}. The libraries of the links: $PKG_NAME-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt."
        echo "# Each line: package-version arch {origin} (licence) [installed]."
        sort /work/apk.list
    } > "/out/dist/$PKG_NAME-$PKG_RELEASE-linux-$PKG_ARCH.components.txt"
    [ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
    ls -l /out/dist /out/source
}

# Start the build: check the host, install the tools of Alpine (the
# words: more packages of Alpine), make the directories.
start() {
    : "${PKG_NAME:?}" "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
    [ -n "${PKG_SOURCE_COMMIT:-}${PKG_SOURCE_TARBALL:-}" ] || die "no [source]"
    # shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
    . /scripts/host.sh
    host_check
    retry apk update
    retry apk upgrade
    retry apk add gcc musl-dev make linux-headers pkgconf binutils curl diffutils file git \
        gpg gpgv gzip bzip2 xz zstd python3 tar "$@"
    src=/work/src
    deps=/work/deps
    mkdir -p "$src" "$deps" /work/maps /work/stage/bin /out/dist /out/source
    export CFLAGS="${CFLAGS:--O2}"
}

stage_check() { # Strip each ELF file of /work/stage; no PT_INTERP, no DT_NEEDED.
    find /work/stage -type f | sort > /work/files.txt
    : > /work/elf.txt
    while read -r c_f; do
        [ "$(head -c 4 "$c_f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
        echo "$c_f" >> /work/elf.txt
        strip "$c_f"
        readelf -lW "$c_f" | grep -q 'Requesting program interpreter' && die "$c_f asks for a program interpreter"
        readelf -dW "$c_f" | grep -q '(NEEDED)' && die "$c_f has a NEEDED entry"
    done < /work/files.txt
    [ -s /work/elf.txt ] || die "no ELF file in /work/stage"
    say "$(wc -l < /work/elf.txt) static ELF files in the stage"
}
# shellcheck source=/dev/null # aux_update, apply_patches, pkg_source_tarball.
. /scripts/pkglib2.sh
