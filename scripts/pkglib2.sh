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

# A build with no [[dep]] has no CPPFLAGS and no LDFLAGS of dep_use: give
# them an empty value (set -u).
CPPFLAGS=${CPPFLAGS:-} LDFLAGS=${LDFLAGS:-}
export CPPFLAGS LDFLAGS

# The source with no tag (the owner, 2026-12-03, "Sources with no tag"):
# the tarball of [source] by its SHA-256 (and its signature when pkg.toml
# gives one). SOURCE_DATE_EPOCH: the newest time of a file in the tarball
# (0 when the tarball gives each file the time 0, as which 2.26).
pkg_source_tarball() {
    t_name=$(basename "$PKG_SOURCE_TARBALL")
    download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$t_name"
    if [ -n "${PKG_SOURCE_SIGNATURE:-}" ]; then
        retry curl -qfsSL --max-time 60 -o "/out/source/$(basename "$PKG_SOURCE_SIGNATURE")" "$PKG_SOURCE_SIGNATURE"
        verify "/out/source/$(basename "$PKG_SOURCE_SIGNATURE")" "/out/source/$t_name" "$PKG_SOURCE_SIGNER"
    fi
    tree=$src/$(unpack "/out/source/$t_name" "$src")
    # The find of busybox has no -printf: stat gives the time of each file.
    SOURCE_DATE_EPOCH=$(find "$tree" -type f -exec stat -c %Y {} + | sort -n | tail -n 1)
    [ -n "$SOURCE_DATE_EPOCH" ] || die "no time of a file in $t_name"
    export SOURCE_DATE_EPOCH
    say "$t_name: SHA-256 $PKG_SOURCE_TARBALL_SHA256 (no tag); SOURCE_DATE_EPOCH $SOURCE_DATE_EPOCH"
}

# On loongarch64: each config.guess and config.sub of DIR that does not
# know loongarch64 (files of before 2021) takes the file of automake.
# Reproduce: build jq 1.8.2 (vendor/oniguruma) in the Alpine minirootfs
# of loongarch64; configure stops at "cannot guess build type".
aux_update() {
    [ "$(uname -m)" = loongarch64 ] || return 0
    # brotli (c/common/platform.h): model("small") is not a model of GCC on
    # loongarch64 (normal, extreme); the hint is empty there. Reproduce:
    # build brotli 1.2.1 in the Alpine minirootfs of loongarch64.
    if [ -f "$1/c/common/platform.h" ] && grep -q '__attribute__((model(M)))' "$1/c/common/platform.h"; then
        sed -i 's|#define BROTLI_MODEL(M) __attribute__((model(M)))|#define BROTLI_MODEL(M) /* M */|' "$1/c/common/platform.h"
        say "brotli: no model attribute (loongarch64)"
    fi
    find "$1" \( -name config.guess -o -name config.sub \) -type f > /work/aux.txt
    [ -s /work/aux.txt ] || return 0
    ls -d /usr/share/automake-* > /dev/null 2>&1 || retry apk add automake > /dev/null
    while read -r a_f; do
        grep -q loongarch64 "$a_f" && continue
        cp /usr/share/automake-*/"$(basename "$a_f")" "$a_f"
        say "${a_f#/work/}: the file of automake (loongarch64)"
    done < /work/aux.txt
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
# OpenSSL: static libraries, the providers in libcrypto (no-module), /etc/ssl
# (OPENSSLDIR); i686: no-asm (cast-586.o has relocations in .text: static-pie).
dep_openssl() {
    dep_source openssl
    cd "$dir" || die "no directory $dir"
    if ! dep_hit openssl dep_openssl "$@"; then
        o_asm=enable-asm
        [ "$PKG_ARCH" != i686 ] || o_asm=no-asm
        ./Configure --prefix="$deps/openssl" --libdir=lib --openssldir=/etc/ssl no-shared no-tests \
            no-docs no-module enable-ktls "$o_asm" "$(openssl_target)" "$@"
        make -j"$(nproc)"
        make install_sw
        dep_store openssl
    fi
    dep_use openssl
    cd / || die "no directory /"
}

# get MAXTIME OUT URL: download URL to OUT, three rounds of each mirror.
# ftpmirror.gnu.org sends a client to a mirror, at times to ftp.gnu.org,
# which refuses the runners: a URL of GNU also tries other mirrors. The
# caller checks the SHA-256 or the signature, so each mirror is safe.
get() {
    g_urls=$3
    case $3 in
        https://ftpmirror.gnu.org/gnu/*)
            g_p=${3#https://ftpmirror.gnu.org/gnu/}
            g_urls="$3 https://mirrors.kernel.org/gnu/$g_p https://mirrors.ocf.berkeley.edu/gnu/$g_p https://ftp.gnu.org/gnu/$g_p"
            ;;
    esac
    for g_round in 1 2 3; do
        for g_url in $g_urls; do
            curl -qfsSL --connect-timeout 30 --max-time "$1" -o "$2" "$g_url" && return 0
            say "round $g_round: $g_url failed"
        done
        sleep $((g_round * 20))
    done
    die "failed 3 rounds: $3"
}

# get_sum SHA256 OUT URL: as get, but with /cache (scripts/prelude.sh) a
# file of /cache/src/SHA256 is the download (T-013). The caller checks the
# SHA-256 of OUT; a bad file of the cache gives a new download.
get_sum() {
    s_c=
    if [ -d /cache ] && [ -w /cache ]; then s_c=/cache/src/$1; fi
    if [ -n "$s_c" ] && [ -f "$s_c" ] && echo "$1  $s_c" | sha256sum -c - > /dev/null 2>&1; then
        cp "$s_c" "$2"
        touch "$s_c"
        say "$(basename "$2"): from the download cache"
        return 0
    fi
    get 900 "$2" "$3"
    [ -n "$s_c" ] || return 0
    echo "$1  $2" | sha256sum -c - > /dev/null 2>&1 || return 0
    mkdir -p /cache/src
    cp "$2" "$s_c.new" && mv "$s_c.new" "$s_c"
}

# The cache of the prefixes of the [[dep]] libraries (T-013): with
# /cache (scripts/prelude.sh), a prefix /work/deps/NAME that a build made
# is in /cache/deps/KEY-SHA256.tar, and the next build with the same KEY
# unpacks it and does not build the library again. The function of the
# dep still fetches, checks and unpacks the source (the source asset and
# $dir stay as with no cache) and still calls dep_use. Each absolute path
# in the prefix (.pc, .la) is /work/deps/NAME in each build, thus a prefix
# from the cache is correct in each build.
#
# dep_key NAME FUNCTION ARGS...: the SHA-256 of each input that can change
# the prefix: the function and its arguments, the two files of the
# functions, the machine, the release of Alpine, the exported variables
# (CC, CFLAGS, PKG_CONFIG, PKG_CONFIG_PATH, SOURCE_DATE_EPOCH, ...; also
# DEP_NAME_* with the SHA-256 or commit of the source), the versions of
# the tools and the -dev packages of Alpine, and the content of each
# earlier prefix in /work/deps. The values of the package (PKG_NAME,
# PKG_SOURCE_*, the DEP_* of other deps) do not change the prefix: they
# are not in the key. A variable that is not in that list is in the key:
# an unknown input gives a miss, not a wrong prefix.
dep_key() {
    {
        echo "static-pkgs dep cache 1"
        printf '<%s>\n' "$@"
        sha256sum /scripts/pkglib.sh /scripts/pkglib2.sh
        uname -m
        cat /etc/alpine-release
        DEP_KEY_PREFIX=DEP_$(echo "$1" | tr 'a-z-' 'A-Z_')_ awk 'BEGIN {
            d = ENVIRON["DEP_KEY_PREFIX"]
            for (k in ENVIRON) {
                if (k == "DEP_KEY_PREFIX" || (k ~ /^DEP_/ && index(k, d) != 1)) continue
                if (k ~ /^(PKG_(NAME|VERSION|RELEASE|TARGETS|PATCHES|OUT_OWNER|SOURCE_.*)|HOSTNAME|HOME|PWD|OLDPWD|SHLVL|_)$/) continue
                v = ENVIRON[k]
                gsub(/\\/, "\\\\", v)
                gsub(/\n/, "\\n", v)
                print k "=" v
            }
        }' | sort
        apk info -v 2> /dev/null | sort |
            grep -E '^(gcc|g\+\+|binutils|make|pkgconf|cmake|samurai|ninja|meson|autoconf|automake|libtool|m4|perl|python3|bash|bison|flex|byacc|texinfo|gettext|coreutils|sed|grep|gawk|findutils|diffutils|[a-z0-9._+-]+-(dev|static))-[0-9]' || true
        cd "$deps" || exit 1
        find . | sort
        find . -type f -exec sha256sum {} + | sort -k 2
        find . -type l | sort | while read -r k_l; do echo "$k_l -> $(readlink "$k_l")"; done
    } | sha256sum | cut -c1-64
}

# dep_hit NAME FUNCTION ARGS...: with /cache, unpack the prefix of the
# key to /work/deps/NAME and give 0. Else give 1; dep_store NAME then
# keeps the prefix that the build makes. A file of the cache with another
# SHA-256 than its name, or with a name out of NAME/, is not used.
# With no /cache, or a second build of NAME in one build: no cache.
dep_hit() {
    h_key=
    [ -d /cache ] && [ -w /cache ] || return 1
    [ ! -e "$deps/$1" ] || return 1
    h_key=$(dep_key "$@")
    [ "${#h_key}" = 64 ] || die "dep $1: no key of the dep cache"
    for h_f in /cache/deps/"$h_key"-*.tar; do
        [ -f "$h_f" ] || continue
        h_sum=${h_f##*-}
        h_sum=${h_sum%.tar}
        if echo "$h_sum  $h_f" | sha256sum -c - > /dev/null 2>&1 &&
            ! tar -tf "$h_f" | grep -qv "^$1\(/.*\)\{0,1\}\$" &&
            tar -C "$deps" --numeric-owner -xpf "$h_f" && [ -d "$deps/$1" ]; then
            touch "$h_f"
            say "dep $1: the prefix from the dep cache ($h_key)"
            h_key=
            return 0
        fi
        say "dep $1: $(basename "$h_f") of the dep cache is bad; it is removed"
        rm -rf "${deps:?}/$1"
        rm -f "$h_f"
    done
    say "dep $1: not in the dep cache ($h_key); build it"
    return 1
}
dep_store() {
    [ -n "${h_key:-}" ] || return 0
    [ -d "$deps/$1" ] || die "dep $1: no prefix $deps/$1"
    mkdir -p /cache/deps
    tar -C "$deps" --sort=name --numeric-owner -cf "/cache/deps/$h_key.new" "$1"
    h_sum=$(sha256sum < "/cache/deps/$h_key.new" | cut -c1-64)
    mv "/cache/deps/$h_key.new" "/cache/deps/$h_key-$h_sum.tar"
    say "dep $1: the prefix is in the dep cache ($h_key)"
    h_key=
}

# ncurses: wide characters, the terminfo library apart (libtinfow), the
# usual terminfo directories of Linux, no programs. The entries of the
# common terminals are in the library (fallbacks): a host with no
# terminfo database works. The first build makes tic and infocmp of the
# same source for the fallbacks. The names libncurses.a, libtinfo.a and
# libcurses.a link to the wide libraries.
NC_FALLBACKS=xterm-256color,xterm,screen-256color,screen,tmux-256color,tmux,linux,vt100,vt220,ansi,dumb,alacritty,kitty,foot,wezterm,st-256color,ghostty
dep_ncurses() {
    dep_source ncurses
    if ! dep_hit ncurses dep_ncurses "$@"; then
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
        dep_store ncurses
    fi
    dep_use ncurses
    CPPFLAGS="$CPPFLAGS -I$deps/ncurses/include/ncursesw"
    cd / || die "no directory /"
}
