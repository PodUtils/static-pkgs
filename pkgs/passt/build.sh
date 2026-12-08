#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static passt and pasta in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of passt and of each [[dep]]. /out/dist:
#   passt-RELEASE-linux-ARCH.tar.gz  ./bin/passt, ./bin/pasta
#   passt-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   passt-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start bash coreutils
pkg_source
apply_patches

# passt: static (GLIBC_NO_STATIC_NSS has no effect with musl), with its
# seccomp filter (seccomp.sh needs bash and fmt of coreutils). pasta is
# passt run by the name pasta. On x86_64, passt runs passt.avx2 of its
# directory when the CPU has AVX2: the archive has it. The Makefile compiles and links in one step:
# -save-temps=obj keeps the objects for the maps of GNU ld
# (/work/maps/PROGRAM.map). The version is the tag (the git archive has no
# .git).
cd "$tree"
t=passt
[ "$(uname -m)" != x86_64 ] || t="passt passt.avx2"
# shellcheck disable=SC2086 # t is a list of words.
make -j"$(nproc)" $t VERSION="$PKG_SOURCE_REF" CPPFLAGS=-DGLIBC_NO_STATIC_NSS \
    LDFLAGS="-static -save-temps=obj -Wl,-Map=/work/maps/"
cd /
cp "$tree/passt" /work/stage/bin/passt
ln -s passt /work/stage/bin/pasta
if [ "$(uname -m)" = x86_64 ]; then
    cp "$tree/passt.avx2" /work/stage/bin/passt.avx2
    ln -s passt.avx2 /work/stage/bin/pasta.avx2
fi
stage_check
b=/work/stage/bin
$b/passt --version 2>&1 | head -n 2
$b/passt --version | head -n1 | grep -q "$PKG_SOURCE_REF" || die "passt --version has not $PKG_SOURCE_REF"
$b/pasta --version | head -n1 | grep -q "^pasta $PKG_SOURCE_REF" || die "pasta --version fails"
pack passt /work/stage
linked
finish
