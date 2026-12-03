#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static helpers of libfuse 2 in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of libfuse, its signature and the patch.
# /out/dist:
#   fuse-RELEASE-linux-ARCH.tar.gz      ./bin/fusermount, ./bin/mount.fuse,
#                                       ./bin/ulockmgr_server
#   fuse-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   fuse-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # fuse2lib.sh of this directory, at /recipe.
. /recipe/fuse2lib.sh

start
pkg_source

# The patches of pkg.toml (PKG_PATCHES), in order; each is a source asset.
for p in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
    (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p") || die "the patch $p does not apply"
    cp "/recipe/$p" "/out/source/$(basename "$p")"
    say "the patch $(basename "$p") applies"
done

# libfuse 2: the static library and the helpers. libtool links each
# helper fully static with -all-static (make, not configure: the tests of
# configure run gcc with no libtool). GNU ld writes the map of each link
# to /work/maps/PROGRAM.map.
fuse2_configure "$tree" --prefix=/usr --enable-lib --enable-util
make -C "$tree" -j"$(nproc)" LDFLAGS="-all-static -Wl,-Map=/work/maps/"
for p in fusermount mount.fuse ulockmgr_server; do
    install -m 0755 "$tree/util/$p" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
for p in fusermount mount.fuse ulockmgr_server; do
    line=$($b/$p -V)
    [ "$line" = "$p version: $PKG_VERSION" ] || die "$p -V gives '$line'"
done
pack fuse /work/stage
linked
finish
