#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static helpers of libfuse 3 in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of libfuse, its signature of signify and
# the patch. /out/dist:
#   fuse3-RELEASE-linux-ARCH.tar.gz     ./bin/fusermount3, ./bin/mount.fuse3
#   fuse3-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   fuse3-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # fuselib.sh of this directory, at /recipe.
. /recipe/fuselib.sh

start meson samurai openssl
pkg_source
s_sig=$(basename "$PKG_SOURCE_TARBALL").sig
retry curl -qfsSL --max-time 60 -o "/out/source/$s_sig" "$PKG_SOURCE_TARBALL.sig"
signify_check "/out/source/$s_sig" "/out/source/$(basename "$PKG_SOURCE_TARBALL")" /recipe/keys/fuse-3.18.pub
cmp -s /recipe/keys/fuse-3.18.pub "$tree/signify/fuse-3.18.pub" || die "keys/fuse-3.18.pub is not the key of the tag"

# The patches of pkg.toml (PKG_PATCHES), in order; each is a source asset.
for p in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
    (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p") || die "the patch $p does not apply"
    cp "/recipe/$p" "/out/source/$(basename "$p")"
    say "the patch $(basename "$p") applies"
done

# libfuse: the static library and the helpers, no examples, no tests. No
# io_uring (it needs liburing and libnuma). The helpers look for
# /etc/fuse.conf, and libfuse3 runs /usr/bin/fusermount3 (or fusermount3
# of PATH). useroot=false: the install sets no owner and no setuid bit.
# GNU ld writes the map of each link to /work/maps/PROGRAM.map.
meson setup /work/build "$tree" --prefix=/usr --sysconfdir=/etc --buildtype=release \
    --default-library=static --wrap-mode=nodownload -Dutils=true -Dexamples=false -Dtests=false \
    -Duseroot=false -Dinitscriptdir= -Dudevrulesdir=/usr/lib/udev/rules.d -Denable-io-uring=false \
    -Dc_link_args="-static -Wl,-Map=/work/maps/"
meson compile -C /work/build
meson install -C /work/build --destdir /work/dst
for p in fusermount3 mount.fuse3; do
    f=$(find /work/dst -type f -name "$p" | head -n1)
    [ -n "$f" ] || die "no program $p"
    install -m 0755 "$f" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
[ "$($b/fusermount3 -V)" = "fusermount3 version: $PKG_VERSION" ] || die "fusermount3 -V gives '$($b/fusermount3 -V)'"
[ "$($b/mount.fuse3 -V)" = "mount.fuse3 version: $PKG_VERSION" ] || die "mount.fuse3 -V gives '$($b/mount.fuse3 -V)'"
pack fuse3 /work/stage
linked
finish
