#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU tar in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of tar and its signature, and the
# tarballs of attr and acl. /out/dist:
#   tar-RELEASE-linux-ARCH.tar.gz       ./bin/tar
#   tar-RELEASE-linux-ARCH.linked.txt   each input file of the link
#   tar-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_attr
dep_acl

# tar: POSIX ACLs (libacl), extended attributes, no SELinux. tar runs the
# programs gzip, bzip2, xz, lzma, lzip, lzop and zstd of PATH for -z, -j,
# -J, --lzma, --lzip, --lzop and --zstd (and by the suffix with -a). The
# configure of tar refuses root, but the build runs as root in its
# container (FORCE_UNSAFE_CONFIGURE). src/xattrs.c of tar 1.35 has its
# own static acl_get_file_at, acl_set_file_at and acl_delete_def_file_at;
# acl 2.4 declares functions of the same names with other types: the
# build gives the functions of tar the prefix tar_ (in src/xattrs.c only).
# libacl.a of acl 2.4 also has getxattrat and the other functions of
# lib/xattr-at.c of tar: -D gives the functions of tar the prefix tar_.
# GNU ld writes the map of the link to /work/maps/tar.map.
cd "$tree"
sed -i -E 's/(^|[^_a-z])(acl_(get_file|set_file|delete_def_file)_at)/\1tar_\2/g' src/xattrs.c
[ "$(grep -c 'tar_acl_' src/xattrs.c)" -ge 6 ] || die "src/xattrs.c has not the names tar_acl_*"
FORCE_UNSAFE_CONFIGURE=1 ./configure --prefix=/usr --with-posix-acls --with-xattrs --without-selinux \
    --disable-nls --disable-rpath LIBS="$(pkgconf --static --libs libacl)" \
    CPPFLAGS="$CPPFLAGS -Dsetxattrat=tar_setxattrat -Dlsetxattrat=tar_lsetxattrat -Dgetxattrat=tar_getxattrat \
    -Dlgetxattrat=tar_lgetxattrat -Dlistxattrat=tar_listxattrat -Dllistxattrat=tar_llistxattrat" \
    LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
grep -q '#define HAVE_POSIX_ACLS' config.h || die "tar has no POSIX ACLs"
grep -q '#define USE_ACL 1' config.h || die "tar has no ACLs of gnulib"
make -j"$(nproc)"
cd /
cp "$tree/src/tar" /work/stage/bin/tar
stage_check
b=/work/stage/bin
line=$($b/tar --version | head -n1)
[ "$line" = "tar (GNU tar) $PKG_VERSION" ] || die "tar --version gives '$line'"
mkdir -p /work/t/d
head -c 100000 /dev/urandom > /work/t/d/f
setfattr -n user.k -v v /work/t/d/f 2> /dev/null || true
for z in -z -j -J --zstd; do
    $b/tar -C /work/t $z --xattrs --acls -cf /work/a.tar d
    $b/tar $z -xOf /work/a.tar d/f | cmp -s - /work/t/d/f || die "tar $z does not round-trip"
done
pack tar /work/stage
linked dep:acl
finish
