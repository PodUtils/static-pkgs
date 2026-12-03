#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static Vim in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of vim and of each [[dep]]. /out/dist:
#   vim-RELEASE-linux-ARCH.tar.gz  ./bin/vim, ./bin/xxd, ./bin/vi, ./bin/view, ./bin/ex, ./bin/rvim, ./bin/rview, ./bin/vimdiff
#   vim-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   vim-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
export PKG_CONFIG="pkgconf --static"
dep_ncurses
dep_attr
dep_acl

# Vim: the huge features (the terminal of libvterm, channels and jobs,
# the netbeans interface, folding, spell, diff, the clipboard of the
# terminal (OSC 52)), no GUI and no X11, ACLs of libacl, the terminal of
# ncurses (wide), no NLS, no interpreters (each needs a shared library),
# no libsodium, no canberra, no GPM, no SELinux; "Compiled by" names
# static-pkgs, not the host of the build. GNU ld writes the map of each
# link to /work/maps/PROGRAM.map; xxd compiles and links in one step:
# -save-temps=obj keeps its object for linked.txt.
cd "$tree"
./configure --prefix=/usr --with-features=huge --enable-gui=no --without-x --disable-nls \
    --enable-acl --with-tlib=ncursesw --enable-terminal --enable-channel --enable-multibyte \
    --disable-libsodium --disable-canberra --disable-gpm --disable-sysmouse --disable-selinux \
    --disable-smack --disable-xattr --disable-perlinterp --disable-pythoninterp \
    --disable-python3interp --disable-rubyinterp --disable-luainterp --disable-tclinterp \
    --disable-mzschemeinterp --with-compiledby=static-pkgs \
    LIBS="$(pkgconf --static --libs libacl ncursesw)" LDFLAGS="$LDFLAGS -static -save-temps=obj -Wl,-Map=/work/maps/" ||
    { [ ! -f src/auto/config.log ] || tail -n 80 src/auto/config.log >&2; die "configure failed"; }
make -j"$(nproc)"
cd /
cp "$tree/src/vim" /work/stage/bin/vim
cp "$tree/src/xxd/xxd" /work/stage/bin/xxd
ln -s vim /work/stage/bin/vi
ln -s vim /work/stage/bin/view
ln -s vim /work/stage/bin/ex
ln -s vim /work/stage/bin/rvim
ln -s vim /work/stage/bin/rview
ln -s vim /work/stage/bin/vimdiff
stage_check
b=/work/stage/bin
$b/vim --version | head -n 3
$b/vim --version | grep -q "Included patches: 1-${PKG_VERSION##*.}$" || die "vim is not $PKG_VERSION"
printf 'b\na\n' > /work/f
$b/vim -Es -N -u NONE -c sort -c wq /work/f
[ "$(tr -d '\n' < /work/f)" = ab ] || die "vim -Es does not sort a file"
pack vim /work/stage
linked dep:ncurses dep:attr dep:acl
finish
