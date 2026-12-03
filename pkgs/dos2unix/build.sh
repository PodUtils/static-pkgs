#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static dos2unix in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of dos2unix and of each [[dep]]. /out/dist:
#   dos2unix-RELEASE-linux-ARCH.tar.gz  ./bin/dos2unix, ./bin/unix2dos, ./bin/mac2unix, ./bin/unix2mac
#   dos2unix-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   dos2unix-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
# The release makes po/dos2unix.pot again: its POT-Creation-Date differs.
TREE_DIFF_OK='po/dos2unix.pot'
# The tarball holds the directory dos2unix/ of the commit.
TREE_SUBDIR=dos2unix
pkg_source

# dos2unix: Unicode (UTF-16 input and output, UCS=1), large files, no NLS
# (no message catalogs). GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
make -C "$tree" -j"$(nproc)" ENABLE_NLS= UCS=1 LFS=1 LDFLAGS_USER="-static -Wl,-Map=/work/maps/" \
    dos2unix unix2dos
cd /
cp "$tree/dos2unix" /work/stage/bin/dos2unix
cp "$tree/unix2dos" /work/stage/bin/unix2dos
ln -s dos2unix /work/stage/bin/mac2unix
ln -s unix2dos /work/stage/bin/unix2mac
stage_check
b=/work/stage/bin
line=$($b/dos2unix --version | head -n1)
case $line in "dos2unix $PKG_VERSION "*) ;; *) die "dos2unix --version gives '$line'" ;; esac
pack dos2unix /work/stage
linked
finish
