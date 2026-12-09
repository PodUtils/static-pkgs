#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static PRoot of rootless-containers in the pinned Alpine
# container (scripts/build.sh starts it). scripts/pkglib.sh has the
# common functions; the build of talloc is the one of pkgs/proot.
#
# Out: /out/source: the git archive of PRoot and the source of each
# [[dep]]. /out/dist:
#   proot-rootless-RELEASE-linux-ARCH.tar.gz   ./bin/proot-rootless
#   proot-rootless-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   proot-rootless-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# bsd-compat-headers: sys/queue.h for proot (headers only; musl has no
# sys/queue.h). waf of talloc runs python3. attr: setfattr and getfattr
# for the test of the extended attribute.
start bsd-compat-headers attr
pkg_source
upver=$PKG_SOURCE_REF
upver=${upver#v}
[ "$upver" = 5.4.0-rootless.4 ] || die "the tag $PKG_SOURCE_REF is not the version 5.4.0-rootless.4"
# uthash: the submodule lib/uthash (headers), not in the git archive.
dep_source uthash
rmdir "$tree/lib/uthash" 2> /dev/null || true
[ ! -e "$tree/lib/uthash" ] || die "$tree/lib/uthash is not empty"
mv "$dir" "$tree/lib/uthash"
export PKG_CONFIG="pkgconf --static"

# talloc: as pkgs/proot: its configure (waf) writes config.h; the build
# compiles talloc.c and lib/replace/replace.c into the static libtalloc.a
# (waf makes a shared library only) and writes talloc.pc.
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

# protobuf-c: the runtime library only (protoc-c needs protobuf of C++).
# src/rootlesscontainers/rootlesscontainers.pb-c.c of PRoot is the output
# of protoc-c of upstream.
dep_ac protobuf-c --disable-protoc CFLAGS="-O2 -fPIC"

# proot: PERSISTENT_CHOWN (the default of the fork) keeps the owner and
# group of a chown under -0 in the extended attribute
# user.rootlesscontainers (protobuf-c). VERSION: the makefile takes it
# from git describe; the git archive has no git. The makefile adds the
# flags of talloc and protobuf-c to LDFLAGS of the environment; -static
# links the static libraries. GNU ld writes the map of each link to
# /work/maps/PROGRAM.map. No Python extension (no swig).
LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/" make -C "$tree/src" -j"$(nproc)" HAS_SWIG= \
    HAS_PYTHON_CONFIG= VERSION="$upver" proot
grep -q '^#define VERSION "'"$upver"'"$' "$tree/src/build.h" || die "build.h has no VERSION $upver"
install -m 0755 "$tree/src/proot" /work/stage/bin/proot-rootless
mv /work/maps/proot.map /work/maps/proot-rootless.map
stage_check
b=/work/stage/bin
$b/proot-rootless -V | grep -q "[[:space:]]$upver\$" || die "proot-rootless -V does not give $upver"
# qemu-user has no ptrace: there the build skips the tests of a run
# (check.sh does the same). A file system with no user extended
# attributes skips the test of the persistent chown.
if $b/proot-rootless true 2> /dev/null; then
    mkdir -p /work/t
    echo hello > /work/t/f
    [ "$($b/proot-rootless -0 id -u)" = 0 ] || die "proot-rootless -0 does not give the uid 0"
    if setfattr -n user.test -v 1 /work/t/f 2> /dev/null; then
        $b/proot-rootless -0 chown 1234:5678 /work/t/f
        [ "$($b/proot-rootless -0 stat -c %u:%g /work/t/f)" = 1234:5678 ] ||
            die "proot-rootless -0 does not keep the owner of a chown"
        getfattr -n user.rootlesscontainers /work/t/f > /dev/null 2>&1 || die "no attribute user.rootlesscontainers"
    else
        say "/work has no user extended attributes: skip the test of the persistent chown"
    fi
else
    say "proot-rootless cannot trace on this host (ptrace): skip the tests of a run"
fi
pack proot-rootless /work/stage
linked dep:talloc dep:protobuf-c
finish
