#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static psmisc in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of psmisc and of each [[dep]]. /out/dist:
#   psmisc-RELEASE-linux-ARCH.tar.gz  ./bin/killall, ./bin/fuser, ./bin/pstree, ./bin/prtstat, ./bin/peekfd, ./bin/pslog
#   psmisc-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   psmisc-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ncurses

# psmisc: the terminfo library of ncurses for pstree, statx, no SELinux
# and no AppArmor (each needs a shared library), no NLS. GNU ld writes the
# map of each link to /work/maps/PROGRAM.map.
cd "$tree"
# The test of configure for the registers of x86_64 (peekfd) includes
# bits/types.h of glibc and fails with musl: give its result.
pk=
[ "$(uname -m)" != x86_64 ] || for r in orig_rax rax rdi rsi rdx; do pk="$pk ac_cv_member_struct_user_regs_struct_$r=yes"; done
# shellcheck disable=SC2086 # pk is a list of words.
./configure --prefix=/usr --bindir=/usr/bin --disable-nls --disable-selinux --disable-apparmor $pk \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
make install DESTDIR=/work/inst
ls -l /work/inst/usr/bin
cd /
cp "/work/inst/usr/bin/killall" /work/stage/bin/killall
cp "/work/inst/usr/bin/fuser" /work/stage/bin/fuser
cp "/work/inst/usr/bin/pstree" /work/stage/bin/pstree
cp "/work/inst/usr/bin/prtstat" /work/stage/bin/prtstat
# peekfd reads the registers of the CPU: configure of psmisc builds it for
# x86_64, aarch64 and some others only (not for s390x, riscv64, i686 with
# musl). It is in the archive when the build makes it.
if [ -f /work/inst/usr/bin/peekfd ]; then
    cp /work/inst/usr/bin/peekfd /work/stage/bin/peekfd
else
    case $PKG_ARCH in amd64 | arm64) die "no peekfd on $PKG_ARCH" ;; esac
    say "no peekfd on $PKG_ARCH (configure of psmisc does not build it)"
fi
cp "/work/inst/usr/bin/pslog" /work/stage/bin/pslog
stage_check
b=/work/stage/bin
line=$($b/pstree -V 2>&1 | head -n1)
case $line in *"pstree (PSmisc) $PKG_VERSION"*) ;; *) die "pstree -V gives '$line'" ;; esac
$b/pstree -p 1 > /dev/null || die "pstree fails"
pack psmisc /work/stage
linked dep:ncurses
finish
