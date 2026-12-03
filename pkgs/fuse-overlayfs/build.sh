#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static fuse-overlayfs in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkgs/fuse3/fuselib.sh builds libfuse3.
#
# Out: /out/source: the git archive of fuse-overlayfs and the tarball of
# libfuse. /out/dist:
#   fuse-overlayfs-RELEASE-linux-ARCH.tar.gz  ./bin/fuse-overlayfs
#   fuse-overlayfs-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   fuse-overlayfs-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/fuse3/fuselib.sh, at /pkgs in the container.
. /pkgs/fuse3/fuselib.sh

start meson samurai openssl autoconf automake
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libfuse3 libfuse

# fuse-overlayfs: autoreconf (autogen.sh) makes configure of the git
# tree. The link is static (-static); GNU ld writes the map to
# /work/maps/fuse-overlayfs.map. dlopen of musl in a static binary loads
# no plugin: the option plugins= gives an error.
cd "$tree"
./autogen.sh
./configure --prefix=/usr LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
install -m 0755 "$tree/fuse-overlayfs" /work/stage/bin/fuse-overlayfs
stage_check
line=$(/work/stage/bin/fuse-overlayfs --version | head -n1)
[ "$line" = "fuse-overlayfs: version $PKG_VERSION" ] || die "fuse-overlayfs --version gives '$line'"
/work/stage/bin/fuse-overlayfs --version | grep -qx "FUSE library version $(dep_get libfuse version)" ||
    die "fuse-overlayfs does not link libfuse $(dep_get libfuse version)"
pack fuse-overlayfs /work/stage
linked dep:libfuse
finish
