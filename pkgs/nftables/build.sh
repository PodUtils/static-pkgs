#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static nftables in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of nftables and of each [[dep]]. /out/dist:
#   nftables-RELEASE-linux-ARCH.tar.gz  ./bin/nft
#   nftables-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   nftables-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libmnl
dep_ac libnftnl CFLAGS="-O2 -fPIC"
dep_ac jansson --disable-dependency-tracking CFLAGS="-O2 -fPIC"
dep_ncurses
dep_ac libedit CFLAGS="-O2 -fPIC"

# nftables: nft with libnftables in it, JSON (jansson), the interactive
# mode of libedit (LIBS: the static libraries of libedit for the test of
# configure), mini-gmp (no GMP), no Python, no manual pages. GNU ld
# writes the map of the link to /work/maps/nft.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --disable-shared --enable-static --with-json \
    --with-cli=editline --with-mini-gmp --disable-man-doc --disable-python \
    LIBS="$(pkgconf --static --libs libedit)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
cd /
cp "$tree/src/nft" /work/stage/bin/nft
stage_check
b=/work/stage/bin
# nft opens a netlink socket of netfilter at its start, also for
# --version. qemu-user has no netlink of netfilter: there nft stops with
# exit 3, and the build checks the version text of the binary only.
if ! line=$($b/nft --version 2> /work/err); then
    grep -q 'Unable to initialize Netlink socket: Protocol not supported' /work/err ||
        { cat /work/err >&2; die "nft --version fails"; }
    strings -a $b/nft | grep -qx "$PKG_VERSION" || die "nft has no version text $PKG_VERSION"
    say "no netlink of netfilter (qemu-user): nft has the text $PKG_VERSION; skip the runs"
else
    case $line in "nftables v$PKG_VERSION "*) ;; *) die "nft --version gives '$line'" ;; esac
    $b/nft -V | grep -Eq 'json:[[:space:]]*yes' || die "nft has no JSON"
    $b/nft -V | grep -Eq 'cli:[[:space:]]*editline' || die "nft has no libedit"
    printf 'table inet t {\n chain c {\n type filter hook input priority 0; policy accept;\n tcp dport 22 accept\n }\n}\n' > /work/r.nft
    if ! $b/nft -c -f /work/r.nft 2> /work/err; then
        grep -q 'Operation not permitted' /work/err || { cat /work/err >&2; die "nft -c rejects a ruleset"; }
        say "nft -c needs CAP_NET_ADMIN, which the container has not: skip"
    fi
fi
pack nftables /work/stage
linked dep:libmnl dep:libnftnl dep:jansson dep:ncurses dep:libedit
finish
