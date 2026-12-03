#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static CPython in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of CPython and the source of each
# [[dep]]. /out/dist:
#   python3-RELEASE-linux-ARCH.tar.gz  ./bin/python3.X, ./bin/python3,
#     ./bin/python (links), ./lib/python3.X (the standard library)
#   python3-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   python3-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# tclsh makes the amalgamation of SQLite; perl runs Configure of OpenSSL.
start tcl perl
pkg_source
x=$(echo "$PKG_VERSION" | cut -d. -f1-2)
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_bzip2
dep_xz
dep_zstd
dep_openssl
# SQLite: the amalgamation of the canonical source as the static library
# libsqlite3.a and its headers, with the extensions that CPython uses.
dep_source sqlite
cd "$dir"
./configure --disable-shared --disable-tcl --enable-fts5 --enable-rtree --enable-math \
    CFLAGS="-O2 -fPIC -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_DBSTAT_VTAB" || ac_fail
make -j"$(nproc)" libsqlite3.a sqlite3.h
mkdir -p "$deps/sqlite/lib/pkgconfig" "$deps/sqlite/include"
cp libsqlite3.a "$deps/sqlite/lib/"
cp sqlite3.h src/sqlite3ext.h "$deps/sqlite/include/"
# shellcheck disable=SC2016 # ${prefix} is a variable of pkg-config.
printf 'prefix=%s\nName: SQLite\nDescription: SQLite\nVersion: %s\nLibs: -L${prefix}/lib -lsqlite3\nLibs.private: -lm\nCflags: -I${prefix}/include\n' \
    "$deps/sqlite" "$(dep_get sqlite version)" > "$deps/sqlite/lib/pkgconfig/sqlite3.pc"
dep_use sqlite
cd /
dep_ac libffi --disable-docs CFLAGS="-O2 -fPIC"
dep_ncurses
dep_ac readline --with-curses CFLAGS="-O2 -fPIC"
# The tests of configure link -lreadline with -ltermcap or -lcurses: with
# the static libraries, tgetent is in libtinfow.a; libtermcap.a is a link
# to it.
ln -sf libtinfow.a "$deps/ncurses/lib/libtermcap.a"
# util-linux: libuuid only (the module _uuid).
dep_ac util-linux --localstatedir=/var --runstatedir=/run --disable-all-programs --enable-libuuid \
    --disable-nls --disable-bash-completion --disable-asciidoc --without-python --without-systemd \
    --without-udev --without-tinfo --without-ncurses --without-readline CFLAGS="-O2 -fPIC"

# CPython: MODULE_BUILDTYPE=static puts each extension module of
# Modules/Setup.stdlib in the interpreter (no shared module, no dlopen).
# The bundled libmpdec (decimal) and expat (pyexpat); no ensurepip at
# install (the module stays), no test modules. LINKFORSHARED is empty: a
# static program exports no symbol. GNU ld writes the map of the link of
# python to /work/maps/python.map (make LDFLAGS, not configure: the tests
# of configure take no map). python finds its prefix from the path of its
# binary (PREFIX/lib/python3.X/os.py); the prefix / is the fallback when
# the binary is /bin/python3 (the image of the release: getpath does not
# find a prefix of /).
cd "$tree"
MODULE_BUILDTYPE=static ./configure --prefix=/ --disable-shared --without-ensurepip \
    --disable-test-modules --with-openssl="$deps/openssl" --with-readline=readline \
    --without-system-libmpdec --without-system-expat --with-lto=no \
    LDFLAGS="$LDFLAGS -static" LINKFORSHARED=" " \
    LIBS="$(pkgconf --static --libs openssl readline ncursesw panelw)" || ac_fail
make -j"$(nproc)" LDFLAGS="-Wl,-Map=/work/maps/" python
# Each module of the standard library that needs a library: it must be
# built in (Modules/config.c lists the built-in modules).
for m in _ssl _hashlib _sqlite3 zlib _bz2 _lzma _zstd _ctypes readline _curses _curses_panel \
    _decimal _uuid pyexpat _socket select mmap _posixsubprocess binascii _json _pickle math; do
    grep -q "\"$m\"" Modules/config.c || die "the module $m is not built in"
done
make DESTDIR=/work/dst install ENSUREPIP=no
cd /

# The stage: the interpreter and the standard library of the install. No
# tests, no tkinter, IDLE or turtledemo (no Tk), no config-$x (the static
# libpython and the files of python3-config), no scripts with a shebang
# of /bin (pydoc3, idle3, python3-config). An empty lib-dynload: the
# landmark of exec_prefix.
l=/work/dst/lib/python$x
[ -f "$l/os.py" ] || die "no $l/os.py"
rm -rf "$l/test" "$l/idlelib" "$l/tkinter" "$l/turtledemo" "$l/turtle.py" "$l"/config-"$x"*
find "$l" -name __pycache__ -type d -prune -exec rm -rf {} +
mkdir -p /work/stage/lib
cp -R "$l" /work/stage/lib/
mkdir -p "/work/stage/lib/python$x/lib-dynload"
install -m 0755 "/work/dst/bin/python$x" "/work/stage/bin/python$x"
ln -s "python$x" /work/stage/bin/python3
ln -s "python$x" /work/stage/bin/python
cp /work/maps/python.map "/work/maps/python$x.map"
stage_check
b=/work/stage/bin/python3
line=$($b --version 2>&1)
[ "$line" = "Python $PKG_VERSION" ] || die "python3 --version gives '$line'"
# The bytecode of the standard library: checked-hash .pyc files (the same
# bytes on each build; python checks the hash of the source).
$b -m compileall -q -j "$(nproc)" --invalidation-mode checked-hash "/work/stage/lib/python$x" > /dev/null ||
    die "compileall fails"
$b -c 'import ssl, sqlite3, zlib, lzma, bz2, ctypes, readline, curses, decimal, uuid, compression.zstd, json' ||
    die "python3 cannot import a module"
$b -c "import sys; assert sys.prefix == '/work/stage', sys.prefix" || die "python3 does not find its prefix"
pack python3 /work/stage
linked dep:openssl dep:sqlite dep:zlib dep:bzip2 dep:xz dep:zstd dep:libffi dep:ncurses dep:readline dep:util-linux
finish
