#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU coreutils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkgscripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of coreutils and its signature, and the
# source of each [[dep]]. /out/dist:
#   coreutils-RELEASE-linux-ARCH.tar.gz  ./bin/coreutils and a link to it
#                                       for each program (./bin/ls, ...)
#   coreutils-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   coreutils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_attr
dep_acl
dep_gmp
dep_openssl

# coreutils: one binary (--enable-single-binary=symlinks) that runs the
# program of its name, with arch, hostname and kill. No stdbuf: it needs
# a shared library for LD_PRELOAD. ACLs, extended attributes (ls reads
# the capabilities of a file by its attribute), GMP for expr and factor, OpenSSL for the digests
# of the sum programs; no SELinux, no NLS. The configure of coreutils
# refuses root, but the build runs as root in its container
# (FORCE_UNSAFE_CONFIGURE). GNU ld writes the map of the link to
# /work/maps/coreutils.map.
cd "$tree"
FORCE_UNSAFE_CONFIGURE=1 ./configure --prefix=/usr --enable-single-binary=symlinks \
    --enable-install-program=arch,hostname,kill --enable-no-install-program=stdbuf \
    --enable-acl --enable-xattr --with-libgmp --with-openssl=yes --without-selinux \
    --disable-nls --disable-rpath LIBS="$(pkgconf --static --libs libacl openssl)" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
for d in HAVE_LIBGMP USE_ACL USE_XATTR; do
    grep -q "#define $d 1" lib/config.h || die "coreutils has no $d"
done
make -j"$(nproc)"
make DESTDIR=/work/dst install-exec
cd /
cp /work/dst/usr/bin/coreutils /work/stage/bin/coreutils
find /work/dst/usr/bin -type l | sort > /work/links.txt
while read -r l; do
    [ "$(readlink "$l")" = coreutils ] || die "$l is not a link to coreutils"
    ln -s coreutils "/work/stage/bin/${l##*/}"
done < /work/links.txt
say "$(wc -l < /work/links.txt) programs"
stage_check
b=/work/stage/bin
for p in ls cat cp chroot sha256sum b2sum factor expr kill hostname arch; do
    [ -L "$b/$p" ] || die "no program $p"
done
line=$($b/ls --version | head -n1)
[ "$line" = "ls (GNU coreutils) $PKG_VERSION" ] || die "ls --version gives '$line'"
[ "$($b/factor 340282366920938463463374607431768211457)" = \
    "340282366920938463463374607431768211457: 59649589127497217 5704689200685129054721" ] ||
    die "factor has no GMP"
[ "$(echo abc | $b/sha256sum)" = "edeaaff3f1774ad2888673770c6d64097e391bc362d7d6fb34982ddf0efd18cb  -" ] ||
    die "sha256sum gives another digest"
pack coreutils /work/stage
linked dep:gmp dep:acl dep:attr dep:openssl
finish
