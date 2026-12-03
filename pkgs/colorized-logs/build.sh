#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree.
# Build the static tools of colorized-logs in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the git archive of the commit and the patch. /out/dist:
#   colorized-logs-RELEASE-linux-ARCH.tar.gz  ./bin/TOOL for each tool
#   colorized-logs-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   colorized-logs-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

bins="ansi2html ansi2txt pipetty ttyrec2ansi"

start cmake samurai
pkg_source
apply_patches

# The cmake build of soarpkgs, with GCC and GNU ld (the map of each link
# goes to /work/maps/TOOL.map). musl has openpty in libc: no libutil.
cmake -S "$tree" -B /work/build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_FLAGS="$CFLAGS" -DCMAKE_EXE_LINKER_FLAGS="-static -Wl,-Map=/work/maps/" \
    -DCMAKE_INSTALL_PREFIX=/usr -DBUILD_SHARED_LIBS=OFF
cmake --build /work/build -j"$(nproc)"
for b in $bins; do
    install -m 0755 "/work/build/$b" "/work/stage/bin/$b"
done
# lesstty is pipetty with another name (a symbolic link, as upstream installs it).
ln -s pipetty /work/stage/bin/lesstty
stage_check
for b in $bins lesstty; do
    line=$("/work/stage/bin/$b" --version)
    [ "$line" = "$b (colorized-logs) $PKG_VERSION" ] || die "$b --version gives '$line'"
done
[ "$(printf '\033[31mred\033[0m\n' | /work/stage/bin/ansi2txt)" = red ] || die "ansi2txt fails"
pack colorized-logs /work/stage
linked
finish
