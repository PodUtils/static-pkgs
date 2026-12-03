#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static shadow in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of shadow and of each [[dep]]. /out/dist:
#   shadow-RELEASE-linux-ARCH.tar.gz  ./bin/chage, ./bin/chfn, ./bin/chgpasswd, ./bin/chpasswd, ./bin/chsh, ./bin/faillog, ./bin/getsubids, ./bin/gpasswd, ./bin/groupadd, ./bin/groupdel, ./bin/groupmod, ./bin/grpck, ./bin/grpconv, ./bin/grpunconv, ./bin/login, ./bin/newgidmap, ./bin/newgrp, ./bin/newuidmap, ./bin/newusers, ./bin/nologin, ./bin/passwd, ./bin/pwck, ./bin/pwconv, ./bin/pwunconv, ./bin/su, ./bin/useradd, ./bin/userdel, ./bin/usermod, ./bin/vipw, ./bin/sg, ./bin/vigr
#   shadow-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   shadow-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
# make dist writes the catalogs of po/ and man/po/ again (new dates and line numbers); README and files of tests/ are links in git and regular files in the tarball.
TREE_DIFF_OK='(man/)?po/[^/]*[.]pot?|File /work/tree/(README|tests/.*) is a symbolic link while file .* is a regular file'
pkg_source
apply_patches
export PKG_CONFIG="pkgconf --static"
dep_attr
dep_acl

# shadow: shadow passwords and groups, subordinate IDs (newuidmap,
# newgidmap, getsubids), ACLs and extended attributes of libacl and
# libattr (useradd and usermod copy them), the hashes SHA-512, SHA-256,
# MD5 and bcrypt (crypt of musl), su, no PAM (a static program cannot load
# a PAM module), no yescrypt (musl has none), no audit, no SELinux, no
# tcb, no libbsd, no logind (libsystemd), no NLS. The patches add --version to each program.
# libtool links with -all-static; GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --bindir=/usr/bin --sbindir=/usr/bin --sysconfdir=/etc --disable-shared \
    --enable-static --without-libpam --with-acl --with-attr --with-bcrypt --without-yescrypt \
    --without-audit --without-selinux --without-tcb --without-libbsd --without-btrfs --without-sssd \
    --with-su --enable-subordinate-ids --with-group-name-max-length=32 --disable-logind --disable-nls \
    --disable-man \
    LIBS="$(pkgconf --static --libs libacl)" || ac_fail
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make install DESTDIR=/work/inst LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/" ubindir=/usr/bin usbindir=/usr/bin
ls -l /work/inst/usr/bin /work/inst/usr/sbin /work/inst/bin /work/inst/sbin 2> /dev/null || true
cd /
cp "/work/inst/usr/bin/chage" /work/stage/bin/chage
cp "/work/inst/usr/bin/chfn" /work/stage/bin/chfn
cp "/work/inst/usr/bin/chgpasswd" /work/stage/bin/chgpasswd
cp "/work/inst/usr/bin/chpasswd" /work/stage/bin/chpasswd
cp "/work/inst/usr/bin/chsh" /work/stage/bin/chsh
cp "/work/inst/usr/bin/faillog" /work/stage/bin/faillog
cp "/work/inst/usr/bin/getsubids" /work/stage/bin/getsubids
cp "/work/inst/usr/bin/gpasswd" /work/stage/bin/gpasswd
cp "/work/inst/usr/bin/groupadd" /work/stage/bin/groupadd
cp "/work/inst/usr/bin/groupdel" /work/stage/bin/groupdel
cp "/work/inst/usr/bin/groupmod" /work/stage/bin/groupmod
cp "/work/inst/usr/bin/grpck" /work/stage/bin/grpck
cp "/work/inst/usr/bin/grpconv" /work/stage/bin/grpconv
cp "/work/inst/usr/bin/grpunconv" /work/stage/bin/grpunconv
cp "/work/inst/usr/bin/login" /work/stage/bin/login
cp "/work/inst/usr/bin/newgidmap" /work/stage/bin/newgidmap
cp "/work/inst/usr/bin/newgrp" /work/stage/bin/newgrp
cp "/work/inst/usr/bin/newuidmap" /work/stage/bin/newuidmap
cp "/work/inst/usr/bin/newusers" /work/stage/bin/newusers
cp "/work/inst/usr/bin/nologin" /work/stage/bin/nologin
cp "/work/inst/usr/bin/passwd" /work/stage/bin/passwd
cp "/work/inst/usr/bin/pwck" /work/stage/bin/pwck
cp "/work/inst/usr/bin/pwconv" /work/stage/bin/pwconv
cp "/work/inst/usr/bin/pwunconv" /work/stage/bin/pwunconv
cp "/work/inst/usr/bin/su" /work/stage/bin/su
cp "/work/inst/usr/bin/useradd" /work/stage/bin/useradd
cp "/work/inst/usr/bin/userdel" /work/stage/bin/userdel
cp "/work/inst/usr/bin/usermod" /work/stage/bin/usermod
cp "/work/inst/usr/bin/vipw" /work/stage/bin/vipw
ln -s newgrp /work/stage/bin/sg
ln -s vipw /work/stage/bin/vigr
stage_check
b=/work/stage/bin
line=$($b/useradd --version | head -n1)
[ "$line" = "useradd (shadow) $PKG_VERSION" ] || die "useradd --version gives '$line'"
pack shadow /work/stage
linked dep:acl
finish
