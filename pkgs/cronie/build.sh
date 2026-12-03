#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static cronie in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of cronie. /out/dist:
#   cronie-RELEASE-linux-ARCH.tar.gz    ./bin/crond, crontab, cronnext,
#                                       anacron
#   cronie-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   cronie-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

progs="crond crontab cronnext anacron"
start
pkg_source

# cronie: inotify (crond reads a changed crontab at once), anacron, the
# system crontab /etc/crontab. No PAM, SELinux or libaudit. The paths of
# a distribution: /etc, /var/spool/cron, /var/spool/anacron, /run. GNU
# ld writes the map of each link to /work/maps/PROGRAM.map. cronie 1.7.2
# is older C (a pointer to a function with no prototype): gnu17, not
# C23, the default of GCC 15.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --runstatedir=/run --with-inotify \
    --enable-anacron --enable-syscrontab --without-pam --without-selinux --without-audit \
    --with-editor=/usr/bin/vi CFLAGS="-O2 -std=gnu17" LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
make DESTDIR=/work/dst install
cd /
for p in $progs; do
    f=$(find /work/dst -type f -name "$p" | head -n1)
    [ -n "$f" ] || die "no program $p"
    install -m 0755 "$f" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in $progs; do
    line=$("$b/$p" -V 2>&1 | head -n1)
    case $line in *"$PKG_VERSION"*) ;; *) die "$p -V gives '$line'" ;; esac
    echo "$p: $line"
done
printf '%s\n' '15 3 * * * echo hi' > /work/good.cron
printf '%s\n' '61 3 * * * echo hi' > /work/bad.cron
$b/crontab -T /work/good.cron || die "crontab -T refuses a good crontab"
if $b/crontab -T /work/bad.cron 2> /dev/null; then die "crontab -T takes a bad crontab"; fi
$b/cronnext -s -t 0 -c /work/good.cron || die "cronnext fails"
pack cronie /work/stage
linked
finish
