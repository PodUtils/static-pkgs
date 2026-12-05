#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static gdb and gdbserver in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of gdb and its signature, and the source
# of each [[dep]]. /out/dist:
#   gdb-RELEASE-linux-ARCH.tar.gz       ./bin/gdb, ./bin/gdbserver,
#                                       ./bin/gdb-add-index, ./share/gdb
#   gdb-RELEASE-linux-ARCH.linked.txt   each input file of the links
#   gdb-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start g++ texinfo bison flex
# The tarball and the commit differ in two files that src-release.sh of
# binutils-gdb changes: configure.ac (it takes texinfo out of
# host_tools) and djunpack.bat (it writes the version).
# shellcheck disable=SC2034 # pkg_source of pkglib.sh reads it.
TREE_DIFF_OK='configure\.ac|djunpack\.bat'
pkg_source
apply_patches
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_xz
dep_zstd
dep_expat
dep_gmp
dep_ac mpfr --with-gmp="$deps/gmp" CFLAGS="-O2 -fPIC"
dep_ncurses
dep_source xxhash
make -C "$dir" -j"$(nproc)" libxxhash.a CFLAGS="-O2 -fPIC"
mkdir -p "$deps/xxhash/lib" "$deps/xxhash/include"
cp "$dir/libxxhash.a" "$deps/xxhash/lib/"
cp "$dir/xxhash.h" "$deps/xxhash/include/"
dep_use xxhash

# gdb: each target (--enable-targets=all), the TUI (ncurses), the
# readline of the tree, MPFR, expat (XML target descriptions), lzma
# (MiniDebugInfo), zstd and zlib (compressed debug sections), xxhash.
# gdbserver for the host. No Python, Guile, babeltrace, debuginfod,
# source-highlight, libipt or simulators. libstdc++ and libgcc are static
# (--with-static-standard-libraries). LIBS: the static ncursesw needs
# tinfow in each link (the tests of configure too). The environment
# gives LIBS and LDFLAGS (-static) to the configure of each directory:
# the top configure does not pass them on. The build is in /work/build;
# GNU ld writes the map of each link to /work/maps/PROGRAM.map.
LIBS="$(pkgconf --static --libs ncursesw)"
LDFLAGS="$LDFLAGS -static -Wl,-Map=/work/maps/"
export LIBS LDFLAGS
mkdir -p /work/build
cd /work/build
"$tree/configure" --prefix=/usr --disable-shared --enable-static --disable-nls --disable-werror \
    --enable-targets=all --enable-64-bit-bfd --enable-tui --with-curses --disable-sim \
    --enable-gdbserver --with-static-standard-libraries --without-python --without-guile \
    --without-babeltrace --without-debuginfod --without-libipt --without-intel-pt \
    --disable-source-highlight --without-amd-dbgapi --with-expat --with-libexpat-prefix="$deps/expat" \
    --with-lzma --with-liblzma-prefix="$deps/xz" --with-zstd --with-system-zlib \
    --with-gmp="$deps/gmp" --with-mpfr="$deps/mpfr" --with-xxhash \
    --with-libxxhash-prefix="$deps/xxhash" --disable-inprocess-agent || ac_fail
# gdbserver links with g++ and -static. gdb links with libtool, which
# takes -static as "the static libtool libraries" only: after the build,
# make links gdb again with -all-static (not for configure: its tests run
# gcc with no libtool).
make -j"$(nproc)" all-gdb all-gdbserver
rm -f /work/build/gdb/gdb
make -C /work/build/gdb gdb LDFLAGS="$LDFLAGS -all-static"
make DESTDIR=/work/dst install-gdb install-gdbserver
cd /
install -m 0755 /work/build/gdb/gdb /work/stage/bin/gdb
install -m 0755 /work/build/gdbserver/gdbserver /work/stage/bin/gdbserver
install -m 0755 /work/dst/usr/bin/gdb-add-index /work/stage/bin/gdb-add-index
# The data of gdb (syscalls, XML target descriptions of the system): gdb
# reads it in /usr/share/gdb, or in the directory of --data-directory.
mkdir -p /work/stage/share
cp -R /work/dst/usr/share/gdb /work/stage/share/gdb
stage_check
b=/work/stage/bin
line=$($b/gdb --version | head -n1)
case $line in "GNU gdb (GDB) $PKG_VERSION") ;; *) die "gdb --version gives '$line'" ;; esac
line=$($b/gdbserver --version | head -n1)
case $line in "GNU gdbserver (GDB) $PKG_VERSION") ;; *) die "gdbserver --version gives '$line'" ;; esac
# shellcheck disable=SC2016 # the answer of gdb, not a variable.
[ "$($b/gdb -nx --batch -ex 'print 1+1')" = '$1 = 2' ] || die "gdb does not print 1+1"
$b/gdb -nx --batch -ex 'show configuration' > /work/conf.txt
cat /work/conf.txt
for f in '--with-expat' '--with-lzma' '--with-xxhash' '--with-curses' '--enable-tui' '--enable-targets=all'; do
    grep -q -- "$f" /work/conf.txt || die "gdb has no $f"
done
pack gdb /work/stage
linked dep:gmp dep:mpfr dep:ncurses dep:expat dep:xz dep:zstd dep:zlib
finish
