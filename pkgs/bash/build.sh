#!/bin/sh
# shellcheck disable=SC2154,SC2016,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU bash in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of bash and its signature, each official
# patch and its signature, and the tarball of ncurses. /out/dist:
#   bash-RELEASE-linux-ARCH.tar.gz      ./bin/bash
#   bash-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   bash-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start bison patch
# The tarball has a po/ka.gmo that msgfmt wrote again at the release.
TREE_DIFF_OK='po/ka.gmo'
pkg_source
dep_ncurses

# The official patches bash53-001 to bash53-NNN (NNN: the last number of
# the version of pkg.toml), in order.
n=${PKG_VERSION##*.}
i=1
while [ "$i" -le "$n" ]; do
    p=$(printf 'bash53-%03d' "$i")
    dep_fetch "$p"
    patch -d "$tree" -p0 -N < "/out/source/$p" > /dev/null || die "the patch $p does not apply"
    i=$((i + 1))
done
grep -q "^#define PATCHLEVEL $n\$" "$tree/patchlevel.h" || die "patchlevel.h is not $n"
say "the patches 1 to $n apply"

# bash: the built-in readline with ncurses (termcap), the malloc of musl,
# job control, no NLS, no loadable builtins (dlopen). GNU ld writes the
# map of the link to /work/maps/bash.map.
cd "$tree"
./configure --prefix=/usr --enable-static-link --without-bash-malloc --with-curses \
    --disable-nls --enable-readline --enable-history --enable-job-control \
    LDFLAGS="$LDFLAGS -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/bash" /work/stage/bin/bash
stage_check
b=/work/stage/bin
line=$($b/bash --version | head -n1)
case $line in "GNU bash, version ${PKG_VERSION%.*}.$n(1)-release "*) ;; *) die "bash --version gives '$line'" ;; esac
[ "$($b/bash -c 'a=(1 2 3); echo $(( ${a[1]} * 21 ))')" = 42 ] || die "bash has no arrays"
[ "$($b/bash -c 'declare -A m=([k]=v); echo ${m[k]}')" = v ] || die "bash has no associative arrays"
pack bash /work/stage
linked dep:ncurses
finish
