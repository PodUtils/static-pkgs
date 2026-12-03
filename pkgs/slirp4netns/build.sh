#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static slirp4netns in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the git archive of slirp4netns and the source of each
# [[dep]]. /out/dist:
#   slirp4netns-RELEASE-linux-ARCH.tar.gz  ./bin/slirp4netns
#   slirp4netns-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   slirp4netns-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# meson builds glib and libslirp; glib needs pcre2, libffi, zlib and
# libintl.h (musl-libintl: musl has the code), each of Alpine with a
# licence that asks for no source. libseccomp needs gperf.
start autoconf automake meson samurai gperf py3-packaging musl-libintl pcre2-dev pcre2-static \
    libffi-dev zlib-dev zlib-static
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libcap
dep_ac libseccomp CFLAGS="-O2 -fPIC"

# glib: static, the options of the build of pkgs/qemu (no libmount, no
# SELinux, no xattr, no NLS, no documents, no tests). meson fetches
# nothing (--wrap-mode=nodownload).
dep_source glib
meson setup /work/build-glib "$dir" --prefix="$deps/glib" --libdir=lib --default-library=static \
    --buildtype=minsize --wrap-mode=nodownload -Dtests=false -Dintrospection=disabled \
    -Dlibmount=disabled -Dselinux=disabled -Dxattr=false -Dnls=disabled -Dman-pages=disabled \
    -Ddocumentation=false -Dsysprof=disabled -Dlibelf=disabled
meson compile -C /work/build-glib
meson install -C /work/build-glib
[ -f "$deps/glib/lib/libglib-2.0.a" ] || die "no static libglib-2.0.a"
dep_use glib

# libslirp: static, with glib.
dep_source libslirp
meson setup /work/build-libslirp "$dir" --prefix="$deps/libslirp" --libdir=lib \
    --default-library=static --buildtype=release --wrap-mode=nodownload
meson compile -C /work/build-libslirp
meson install -C /work/build-libslirp
[ -f "$deps/libslirp/lib/libslirp.a" ] || die "no static libslirp.a"
dep_use libslirp

# slirp4netns: autogen.sh (autoreconf) makes configure of the git tree.
# sandbox.c takes sys/capability.h of libcap, but calls capget and capset
# of Linux itself: the link takes no file of libcap. The link is static;
# GNU ld writes the map to /work/maps/slirp4netns.map.
cd "$tree"
./autogen.sh
./configure --prefix=/usr LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
install -m 0755 "$tree/slirp4netns" /work/stage/bin/slirp4netns
stage_check
b=/work/stage/bin
$b/slirp4netns --version > /work/v.txt
cat /work/v.txt
grep -qx "slirp4netns version $PKG_VERSION" /work/v.txt || die "slirp4netns does not report $PKG_VERSION"
grep -qx "libslirp: $(dep_get libslirp version)" /work/v.txt || die "slirp4netns does not link libslirp $(dep_get libslirp version)"
grep -qx "libseccomp: $(dep_get libseccomp version)" /work/v.txt || die "slirp4netns does not link libseccomp $(dep_get libseccomp version)"
pack slirp4netns /work/stage
linked dep:glib dep:libslirp dep:libseccomp
finish
