#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static proot and care in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the git archive of proot and the source of each
# [[dep]]. /out/dist:
#   proot-RELEASE-linux-ARCH.tar.gz     ./bin/proot, ./bin/care
#   proot-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   proot-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# g++: the link of care names -lstdc++. waf of talloc runs python3.
# bsd-compat-headers: sys/queue.h for proot (headers only; musl has no
# sys/queue.h).
start g++ bsd-compat-headers
pkg_source
# uthash: the submodule lib/uthash (headers), not in the git archive.
dep_source uthash
rmdir "$tree/lib/uthash" 2> /dev/null || true
[ ! -e "$tree/lib/uthash" ] || die "$tree/lib/uthash is not empty"
mv "$dir" "$tree/lib/uthash"
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_xz
dep_ac lzo CFLAGS="-O2 -fPIC -std=gnu17"

# talloc: its configure (waf) writes config.h; the build compiles
# talloc.c and lib/replace/replace.c into the static libtalloc.a (waf
# makes a shared library only) and writes talloc.pc.
dep_source talloc
cd "$dir"
./configure --prefix="$deps/talloc" --disable-python --disable-rpath > /work/talloc-configure.log 2>&1 ||
    { tail -n 40 /work/talloc-configure.log >&2; die "the configure of talloc failed"; }
t_flags="-O2 -fPIC -D_GNU_SOURCE -D__STDC_WANT_LIB_EXT1__=1 -DHAVE_CONFIG_H=1 -D_REENTRANT -Ibin/default -I. -Ilib/replace"
mkdir -p "$deps/talloc/lib/pkgconfig" "$deps/talloc/include"
# shellcheck disable=SC2086 # t_flags is a list of words.
gcc $t_flags -c talloc.c -o "$deps/talloc/talloc.o"
# shellcheck disable=SC2086 # t_flags is a list of words.
gcc $t_flags -c lib/replace/replace.c -o "$deps/talloc/replace.o"
ar rcs "$deps/talloc/lib/libtalloc.a" "$deps/talloc/talloc.o" "$deps/talloc/replace.o"
cp talloc.h "$deps/talloc/include/"
# shellcheck disable=SC2016 # the variables of talloc.pc, for pkg-config.
printf '%s\n' "prefix=$deps/talloc" 'libdir=${prefix}/lib' 'includedir=${prefix}/include' '' \
    'Name: talloc' 'Description: A hierarchical pool based memory system' \
    "Version: $(dep_get talloc version)" 'Libs: -L${libdir} -ltalloc' 'Cflags: -I${includedir}' \
    > "$deps/talloc/lib/pkgconfig/talloc.pc"
dep_use talloc
cd /

# libarchive for care: zlib, xz and lzo; no programs.
dep_ac libarchive --disable-bsdtar --disable-bsdcpio --disable-bsdcat --disable-bsdunzip \
    --disable-acl --disable-xattr --with-zlib --with-lzma --with-lzo2 --without-bz2lib \
    --without-zstd --without-lz4 --without-libb2 --without-openssl --without-mbedtls \
    --without-nettle --without-xml2 --without-expat CFLAGS="-O2 -fPIC"

# proot and care: the makefile adds the flags of talloc and libarchive
# to LDFLAGS of the environment; -static makes it link care with the
# static libraries of libarchive. GNU ld writes the map of each link to
# /work/maps/PROGRAM.map. No Python extension (WITHOUT_PYTHON).
LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" make -C "$tree/src" -j"$(nproc)" WITHOUT_PYTHON=1 \
    PKG_CONFIG=pkgconf proot care
for p in proot care; do
    install -m 0755 "$tree/src/$p" "/work/stage/bin/$p"
done
stage_check
b=/work/stage/bin
$b/proot -V | grep -q "[[:space:]]$PKG_VERSION\$" || die "proot -V does not give $PKG_VERSION"
$b/care -V | grep -q '[[:space:]]2\.[0-9.]*$' || die "care -V gives no version"
# qemu-user has no ptrace: there the build skips the tests of a run
# (check.sh does the same).
if $b/proot true 2> /dev/null; then
    mkdir -p /work/t
    echo hello > /work/t/f
    [ "$($b/proot -b /work/t:/mnt cat /mnt/f)" = hello ] || die "proot -b does not bind a directory"
    [ "$($b/proot -0 id -u)" = 0 ] || die "proot -0 does not give the uid 0"
    (cd /work && $b/care -o /work/c.tar.gz cat /work/t/f > /dev/null 2>&1) || die "care fails"
    tar -tzf /work/c.tar.gz | grep -q 're-execute.sh' || die "the archive of care has no re-execute.sh"
else
    say "proot cannot trace on this host (ptrace): skip the tests of a run"
fi
pack proot /work/stage
linked dep:talloc dep:libarchive
finish
