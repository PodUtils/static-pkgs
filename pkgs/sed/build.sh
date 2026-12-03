#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU sed in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of sed and of each [[dep]]. /out/dist:
#   sed-RELEASE-linux-ARCH.tar.gz  ./bin/sed
#   sed-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   sed-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_attr
dep_acl

# sed: ACLs of libacl (sed -i keeps them), no SELinux, no NLS. GNU ld
# writes the map of the link to /work/maps/sed.map.
cd "$tree"
./configure --prefix=/usr --enable-acl --without-selinux --disable-nls \
    LIBS="$(pkgconf --static --libs libacl)" LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
grep -q '#define USE_ACL 1' config.h || die "sed has no ACLs"
make -j"$(nproc)"
cd /
cp "$tree/sed/sed" /work/stage/bin/sed
stage_check
b=/work/stage/bin
line=$($b/sed --version | head -n1)
case $line in *"sed (GNU sed) $PKG_VERSION") ;; *) die "sed --version gives '$line'" ;; esac
[ "$(echo abc | $b/sed -E 's/(b+)/[\1]/')" = "a[b]c" ] || die "sed -E does not substitute"
pack sed /work/stage
linked dep:attr dep:acl
finish
