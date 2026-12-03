#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static GNU Binutils in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of binutils and of each [[dep]]. /out/dist:
#   binutils-RELEASE-linux-ARCH.tar.gz  ./bin/addr2line, ./bin/ar, ./bin/as, ./bin/c++filt, ./bin/elfedit, ./bin/gprof, ./bin/ld, ./bin/nm, ./bin/objcopy, ./bin/objdump, ./bin/ranlib, ./bin/readelf, ./bin/size, ./bin/strings, ./bin/strip, ./bin/ld.bfd
#   binutils-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   binutils-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start bison flex texinfo
# src-release.sh of the release removes texinfo from host_tools of configure.ac.
TREE_DIFF_OK='configure.ac'
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_zstd
dep_ac jansson --disable-dependency-tracking CFLAGS="-O2 -fPIC"

# Binutils: each target of BFD (objdump, readelf, nm and ld know each
# format; as and ld make code for the machine of the host), 64-bit BFD,
# deterministic archives, compressed debug sections (zlib, zstd), the
# package metadata of ld (jansson), no plugins (a static program cannot
# load one), no gprofng (C++ and shared libraries), no gdb and no sim,
# no NLS. libtool links with -all-static; GNU ld writes the map of each
# link to /work/maps/PROGRAM.map. A program of the build has another name
# than the installed program: copy its map.
mkdir -p /work/build
cd /work/build
"$tree/configure" --prefix=/usr --disable-nls --disable-shared --enable-static --disable-werror \
    --enable-targets=all --enable-64-bit-bfd --enable-deterministic-archives --disable-plugins \
    --disable-gprofng --disable-gdb --disable-gdbserver --disable-sim --disable-libdecnumber \
    --disable-readline --disable-libctf --without-debuginfod --with-system-zlib --with-zstd \
    --enable-jansson || ac_fail
# The configure of each directory runs first, with no -all-static (a flag
# of libtool, not of gcc).
make -j"$(nproc)" configure-host
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make install DESTDIR=/work/inst LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
ls -l /work/inst/usr/bin
for m in as-new:as ld-new:ld nm-new:nm strip-new:strip cxxfilt:c++filt; do
    cp "/work/maps/${m%%:*}.map" "/work/maps/${m#*:}.map"
done
cd /
cp "/work/inst/usr/bin/addr2line" /work/stage/bin/addr2line
cp "/work/inst/usr/bin/ar" /work/stage/bin/ar
cp "/work/inst/usr/bin/as" /work/stage/bin/as
cp "/work/inst/usr/bin/c++filt" /work/stage/bin/c++filt
cp "/work/inst/usr/bin/elfedit" /work/stage/bin/elfedit
cp "/work/inst/usr/bin/gprof" /work/stage/bin/gprof
cp "/work/inst/usr/bin/ld" /work/stage/bin/ld
cp "/work/inst/usr/bin/nm" /work/stage/bin/nm
cp "/work/inst/usr/bin/objcopy" /work/stage/bin/objcopy
cp "/work/inst/usr/bin/objdump" /work/stage/bin/objdump
cp "/work/inst/usr/bin/ranlib" /work/stage/bin/ranlib
cp "/work/inst/usr/bin/readelf" /work/stage/bin/readelf
cp "/work/inst/usr/bin/size" /work/stage/bin/size
cp "/work/inst/usr/bin/strings" /work/stage/bin/strings
cp "/work/inst/usr/bin/strip" /work/stage/bin/strip
ln -s ld /work/stage/bin/ld.bfd
stage_check
b=/work/stage/bin
line=$($b/objdump --version | head -n1)
# The version of the build of 2.47 is 2.47.DATE (the date of bfd/version.h).
case $line in "GNU objdump (GNU Binutils) $PKG_VERSION"*) ;; *) die "objdump --version gives '$line'" ;; esac
$b/objdump -i | grep -q 'elf64-littleaarch64' || die "objdump has not each target"
$b/readelf -h $b/ar | grep -q 'Machine:' || die "readelf fails"
pack binutils /work/stage
linked dep:zlib dep:zstd dep:jansson
finish
