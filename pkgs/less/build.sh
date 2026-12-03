#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static less in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of less and of each [[dep]]. /out/dist:
#   less-RELEASE-linux-ARCH.tar.gz  ./bin/less, ./bin/lessecho
#   less-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   less-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ncurses
dep_pcre2

# less: the terminal of ncurses (the common terminals are built in), the
# patterns of PCRE2, the editor vi for the command v. GNU ld writes the
# map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --with-regex=pcre2 --with-editor=vi \
    LIBS="$(pkgconf --static --libs ncursesw libpcre2-8)" LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" ||
    ac_fail
make -j"$(nproc)" less lessecho
cd /
cp "$tree/less" /work/stage/bin/less
cp "$tree/lessecho" /work/stage/bin/lessecho
stage_check
b=/work/stage/bin
line=$($b/less --version | head -n1)
case $line in "less $PKG_VERSION "*) ;; *) die "less --version gives '$line'" ;; esac
printf 'a\nb\nc\n' > /work/f
[ "$(TERM=dumb $b/less -F /work/f | tr -d '\n')" = abc ] || die "less -F does not show a file"
pack less /work/stage
linked dep:ncurses dep:pcre2
finish
