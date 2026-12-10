#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static programs of libnbd in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkgs/fuse3/fuselib.sh builds libfuse3.
#
# Out: /out/source: the signed tarball of libnbd and the source of each
# [[dep]]. /out/dist:
#   libnbd-RELEASE-linux-ARCH.tar.gz  ./bin/nbdinfo, nbdcopy, nbddump, nbdfuse
#   libnbd-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   libnbd-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # pkgs/fuse3/fuselib.sh, at /pkgs in the container.
. /pkgs/fuse3/fuselib.sh

# meson, samurai: libfuse. openssl: the check of the signature of
# signify of libfuse. bash: configure of libnbd asks for bash 4 (for its
# tests); with no bash, its test of the version gives an error of sh.
start meson samurai openssl bash
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_libfuse3 libfuse
# libxml2: the minimum library (the URI functions that libnbd uses) with
# threads (libnbd is thread-safe), no Python, no zlib, no iconv.
dep_ac libxml2 --with-minimum --with-threads --without-python --without-zlib --without-iconv \
    --without-icu --without-modules CFLAGS="-O2 -fPIC"

# libnbd: the library (static), nbdinfo, nbdcopy, nbddump and nbdfuse.
# No TLS (no GnuTLS), no language bindings, no nbdublk (libublksrv and
# liburing), no nbdsh (Python), no manual pages (the tarball has them;
# the archive has bin/ only). The links are static (-all-static of
# libtool); GNU ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --without-gnutls --with-libxml2 \
    --enable-fuse --disable-ublk --disable-ocaml --disable-python --disable-golang --disable-rust \
    --without-bash-completions > /work/configure.out || ac_fail
cat /work/configure.out
grep -q '^#define HAVE_LIBXML2 1' config.h || die "configure does not find libxml2"
grep -q '^#define HAVE_FUSE 1' config.h || die "configure does not find libfuse 3"
grep -q '^#define HAVE_GNUTLS' config.h && die "configure finds GnuTLS"
progs="nbdinfo nbdcopy nbddump nbdfuse"
# The directories of the library, in the order of SUBDIRS of Makefile.am.
for d in generator include common/include common/utils lib; do
    make -j"$(nproc)" -C "$d"
done
for p in $progs; do
    make -j"$(nproc)" -C "${p#nbd}" "$p" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
done
cd /
for p in $progs; do
    install -m 0755 "$tree/${p#nbd}/$p" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in $progs; do
    "$b/$p" --version > /work/v.txt 2>&1 || die "$p --version fails: $(cat /work/v.txt)"
    sed -n 1p /work/v.txt | grep -qx "$p $PKG_VERSION" || die "$p --version gives '$(sed -n 1p /work/v.txt)'"
    sed -n 2p /work/v.txt | grep -qx "libnbd $PKG_VERSION" || die "$p does not link libnbd $PKG_VERSION"
done
pack libnbd /work/stage
linked dep:libfuse dep:libxml2
finish
