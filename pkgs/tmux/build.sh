#!/bin/sh
# Build the fully static tmux in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* and DEP_* values of scripts/pkg.py
# env, PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   tmux-VERSION.tar.gz                 the release tarball of upstream
#   libevent-VERSION-stable.tar.gz and .asc  the tarball of libevent and
#                                       its signature
#   ncurses-VERSION.tar.gz and .sig     the tarball of ncurses and its
#                                       signature
# and /out/dist (the assets of this host):
#   tmux-RELEASE-linux-ARCH.tar.gz      ./bin/tmux
#   tmux-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   tmux-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "tmux: $*"; }
die() { echo "tmux: $*" >&2; exit 1; }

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

# The value DEP_NAME_KEY of scripts/pkg.py env for the [[dep]] NAME and
# the key KEY (signature, signer).
dep_get() {
    v=DEP_$(echo "$1" | tr 'a-z-' 'A-Z_')_$(echo "$2" | tr 'a-z-' 'A-Z_')
    case $v in *[!A-Z0-9_]*) die "no variable $v" ;; esac
    eval "printf '%s\\n' \"\${$v:?}\""
}

# Download the signed tarball of the dep NAME (URL, SHA256, ASSET), check
# it, and extract it to the source directory.
dep_source() {
    download "$2" "$3" "/out/source/$4"
    dsig_url=$(dep_get "$1" signature)
    dsig=$(basename "$dsig_url")
    retry curl -qfsSL --max-time 60 -o "/out/source/$dsig" "$dsig_url"
    verify "/out/source/$dsig" "/out/source/$4" "$(dep_get "$1" signer)"
    tar -xzf "/out/source/$4" -C "$src"
    [ -d "$src/${4%.tar.gz}" ] || die "$4 has no ${4%.tar.gz}/"
    aux_update "$src/${4%.tar.gz}"
}

# aux_update of scripts/pkglib2.sh (it uses say and retry of this file):
# on loongarch64, the config.guess and config.sub of automake.
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

# The common options of the two builds of ncurses: static, with the
# terminfo library apart (libtinfow), and no C++, Ada or manual pages.
# The library looks for terminfo in the usual directories of Linux.
nc_opts="--without-shared --with-normal --without-debug --without-profile --without-cxx
--without-cxx-binding --without-ada --without-manpages --without-tests --with-termlib
--disable-db-install --with-default-terminfo-dir=/usr/share/terminfo
--with-terminfo-dirs=/etc/terminfo:/lib/terminfo:/usr/share/terminfo:/usr/lib/terminfo"
# The entries in the library: the terminal of a host with no terminfo
# database is one of these.
fallbacks=xterm-256color,xterm,screen-256color,screen,tmux-256color,tmux,linux,vt100,vt220,ansi,dumb,alacritty,kitty,foot,wezterm,st-256color,ghostty

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
: "${DEP_LIBEVENT_VERSION:?}" "${DEP_LIBEVENT_TARBALL:?}" "${DEP_LIBEVENT_TARBALL_SHA256:?}" "${DEP_LIBEVENT_ASSET:?}"
: "${DEP_NCURSES_VERSION:?}" "${DEP_NCURSES_TARBALL:?}" "${DEP_NCURSES_TARBALL_SHA256:?}" "${DEP_NCURSES_ASSET:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The build of tmux, libevent and ncurses: a C compiler, make, pkgconf
# and the headers of Linux. configure of tmux needs yacc (byacc), also
# when the tarball holds cmd-parse.c. libevent and ncurses come from the pinned
# tarballs of [[dep]]; no other library of Alpine but musl and the runtime
# of GCC is in the link. python3 runs link-inputs.py.
retry apk add gcc make musl-dev linux-headers pkgconf byacc
retry apk add binutils curl diffutils file git gpg gpgv gzip python3 tar

src=/work/src
name=$(basename "$PKG_SOURCE_TARBALL")
tree=$src/tmux-$PKG_VERSION
mkdir -p "$src" /work/maps /out/dist /out/source

# The tarball of tmux: its SHA-256 (upstream signs no tarball).
download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$name"
tar -xzf "/out/source/$name" -C "$src"
[ -d "$tree" ] || die "$name has no tmux-$PKG_VERSION/"

# The tag is the commit, and each file of the commit has the same bytes in
# the tarball. The tarball adds the files of autotools.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
mkdir -p /work/tree
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
# aux_update changes the tarball (loongarch64): change the commit the same way.
aux_update "$tree"
aux_update /work/tree > /dev/null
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

dep_source libevent "$DEP_LIBEVENT_TARBALL" "$DEP_LIBEVENT_TARBALL_SHA256" "$DEP_LIBEVENT_ASSET"
dep_source ncurses "$DEP_NCURSES_TARBALL" "$DEP_NCURSES_TARBALL_SHA256" "$DEP_NCURSES_ASSET"

# libevent: the static libraries in /work/deps/libevent. tmux takes
# libevent_core.
mkdir -p /work/out/libevent
cd /work/out/libevent
"$src/${DEP_LIBEVENT_ASSET%.tar.gz}/configure" --prefix=/work/deps/libevent --disable-shared \
    --enable-static --disable-openssl --disable-samples --disable-libevent-regress --disable-debug-mode
make -j"$(nproc)"
make install
[ -f /work/deps/libevent/lib/libevent_core.a ] || die "no static libevent_core.a"

# ncurses, first build: tic and infocmp of the same source. The second
# build runs them to write the entries of the fallbacks into the library
# (MKfallback.sh: tic compiles misc/terminfo.src of the source).
nc_src=$src/${DEP_NCURSES_ASSET%.tar.gz}
mkdir -p /work/out/ncurses-tools /work/out/ncurses
cd /work/out/ncurses-tools
# shellcheck disable=SC2086 # nc_opts is a list of words.
"$nc_src/configure" --prefix=/work/tools $nc_opts
make -j"$(nproc)"
[ -x progs/tic ] || die "no tic of ncurses"
[ -x progs/infocmp ] || die "no infocmp of ncurses"
# ncurses, second build: the static libraries, the headers and the files
# of pkg-config in /work/deps/ncurses, with the fallbacks.
cd /work/out/ncurses
# shellcheck disable=SC2086 # nc_opts is a list of words.
"$nc_src/configure" --prefix=/work/deps/ncurses $nc_opts --without-progs \
    --enable-pc-files --with-pkg-config-libdir=/work/deps/ncurses/lib/pkgconfig \
    --with-fallbacks="$fallbacks" \
    --with-tic-path=/work/out/ncurses-tools/progs/tic \
    --with-infocmp-path=/work/out/ncurses-tools/progs/infocmp
make -j"$(nproc)"
make install
ls /work/deps/ncurses/lib/libtinfow.a /work/deps/ncurses/lib/pkgconfig/tinfow.pc > /dev/null ||
    die "no static libtinfow.a and tinfow.pc"

# tmux: --enable-static links with -static and asks pkg-config for the
# static libraries. GNU ld writes the map of the link of tmux to
# /work/maps/tmux.map.
export PKG_CONFIG_PATH=/work/deps/libevent/lib/pkgconfig:/work/deps/ncurses/lib/pkgconfig
cd "$tree"
./configure --prefix=/work/dst --enable-static LDFLAGS=-Wl,-Map=/work/maps/
make -j"$(nproc)"
[ -x "$tree/tmux" ] || die "no tmux"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
bin=$stage/bin/tmux
mkdir -p "$stage/bin"
cp "$tree/tmux" "$bin"
chmod 0755 "$bin"
strip "$bin"
readelf -lW "$bin" | grep -q 'Requesting program interpreter' && die "tmux asks for a program interpreter"
readelf -dW "$bin" | grep -q '(NEEDED)' && die "tmux has a NEEDED entry"
file "$bin"
[ "$("$bin" -V)" = "tmux $PKG_VERSION" ] || die "tmux does not report tmux $PKG_VERSION"

# A client in a pane attaches to the server with TERM=xterm-256color, with
# no terminfo database: the build moves each terminfo directory of the
# container away (ncurses-terminfo-base of Alpine has /etc/terminfo).
# Then the entry is the fallback in the library, as on a distroless host.
for d in /etc/terminfo /lib/terminfo /usr/share/terminfo /usr/lib/terminfo; do
    [ ! -e "$d" ] || mv "$d" "$d.away"
done
unset TERMINFO TERMINFO_DIRS
HOME=/work/home
export HOME
sock=/work/tmux.sock
"$bin" -S "$sock" -f /dev/null new-session -d -s a -x 80 -y 24
"$bin" -S "$sock" -f /dev/null new-session -d -s b -x 80 -y 24 \
    env -u TMUX TERM=xterm-256color "$bin" -S "$sock" -f /dev/null attach -t a
n=0
until [ "$("$bin" -S "$sock" list-clients -F '#{client_termname}')" = xterm-256color ]; do
    n=$((n + 1))
    [ "$n" -le 50 ] || { "$bin" -S "$sock" capture-pane -p -t b >&2; die "no client of xterm-256color attaches"; }
    sleep 0.1
done
"$bin" -S "$sock" kill-server
say "a client with TERM=xterm-256color attaches to the server with no terminfo database"
for d in /etc/terminfo /lib/terminfo /usr/share/terminfo /usr/lib/terminfo; do
    [ ! -e "$d.away" ] || mv "$d.away" "$d"
done

tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/tmux-$suffix.tar.gz"
gzip -t "/out/dist/tmux-$suffix.tar.gz"

# Each input file of the link of tmux: its owner (tmux: the tree of the
# tarball; dep:NAME: /work/deps/NAME; apk:NAME: a package of Alpine), its
# version, its licence and its source asset (scripts/pkg.py linked checks
# it).
apk list --installed > /work/apk.list
python3 -I /scripts/link-inputs.py /work/maps/tmux.map "$tree" > /work/inputs.txt
{
    echo "# The input files of the static link of tmux."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            "$tree"/*) printf '%s\ttmux\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            /work/deps/libevent/*) printf '%s\tdep:libevent\t%s\t-\t%s\n' "$f" "$DEP_LIBEVENT_VERSION" "$DEP_LIBEVENT_ASSET" ;;
            /work/deps/ncurses/*) printf '%s\tdep:ncurses\t%s\t-\t%s\n' "$f" "$DEP_NCURSES_VERSION" "$DEP_NCURSES_ASSET" ;;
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
} > "/out/dist/tmux-$suffix.linked.txt"
for o in tmux dep:libevent dep:ncurses; do
    grep -q "	$o	" "/out/dist/tmux-$suffix.linked.txt" || die "linked.txt has no file of $o"
done
cat "/out/dist/tmux-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of tmux $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# tmux $PKG_SOURCE_REF $PKG_SOURCE_COMMIT, libevent $DEP_LIBEVENT_VERSION, ncurses $DEP_NCURSES_VERSION."
    echo "# The libraries of the link: tmux-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/tmux-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
