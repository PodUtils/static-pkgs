#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static procps-ng in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of procps-ng and of each [[dep]]. /out/dist:
#   procps-ng-RELEASE-linux-ARCH.tar.gz  ./bin/ps, ./bin/top, ./bin/free, ./bin/kill, ./bin/pgrep, ./bin/pidof, ./bin/pmap, ./bin/pwdx, ./bin/slabtop, ./bin/sysctl, ./bin/tload, ./bin/uptime, ./bin/vmstat, ./bin/w, ./bin/watch, ./bin/hugetop, ./bin/pkill, ./bin/pidwait
#   procps-ng-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   procps-ng-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ncurses

# procps-ng: the static library libproc2 in each program, ncurses (wide)
# for top, watch (8-bit and UTF-8), slabtop and hugetop, no systemd, no
# NLS. libtool links with -all-static; GNU ld writes the map of each link
# to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --bindir=/usr/bin --sbindir=/usr/bin --disable-shared --enable-static \
    --disable-nls --disable-rpath --without-systemd --without-elogind --enable-watch8bit \
    --with-ncurses LIBS="$(pkgconf --static --libs ncursesw)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make install DESTDIR=/work/inst LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
ls -l /work/inst/usr/bin
# The program ps is src/ps/pscommand of the build.
cp /work/maps/pscommand.map /work/maps/ps.map
cd /
cp "/work/inst/usr/bin/ps" /work/stage/bin/ps
cp "/work/inst/usr/bin/top" /work/stage/bin/top
cp "/work/inst/usr/bin/free" /work/stage/bin/free
cp "/work/inst/usr/bin/kill" /work/stage/bin/kill
cp "/work/inst/usr/bin/pgrep" /work/stage/bin/pgrep
cp "/work/inst/usr/bin/pidof" /work/stage/bin/pidof
cp "/work/inst/usr/bin/pmap" /work/stage/bin/pmap
cp "/work/inst/usr/bin/pwdx" /work/stage/bin/pwdx
cp "/work/inst/usr/bin/slabtop" /work/stage/bin/slabtop
cp "/work/inst/usr/bin/sysctl" /work/stage/bin/sysctl
cp "/work/inst/usr/bin/tload" /work/stage/bin/tload
cp "/work/inst/usr/bin/uptime" /work/stage/bin/uptime
cp "/work/inst/usr/bin/vmstat" /work/stage/bin/vmstat
cp "/work/inst/usr/bin/w" /work/stage/bin/w
cp "/work/inst/usr/bin/watch" /work/stage/bin/watch
cp "/work/inst/usr/bin/hugetop" /work/stage/bin/hugetop
ln -s pgrep /work/stage/bin/pkill
ln -s pgrep /work/stage/bin/pidwait
stage_check
b=/work/stage/bin
line=$($b/ps --version | head -n1)
case $line in *"procps-ng $PKG_VERSION"*) ;; *) die "ps --version gives '$line'" ;; esac
$b/ps -o pid,comm -p 1 | grep -q '^ *1 ' || die "ps does not show the process 1"
$b/free -m | grep -q '^Mem:' || die "free fails"
$b/sysctl -n kernel.ostype | grep -qx Linux || die "sysctl fails"
pack procps-ng /work/stage
linked dep:ncurses
finish
