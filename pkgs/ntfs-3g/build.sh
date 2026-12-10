#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree and src.
# Build the static ntfs-3g in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh and scripts/pkglib2.sh
# have the common functions.
#
# Out: /out/source: the tarball of NTFS-3G and the patches. /out/dist:
#   ntfs-3g-RELEASE-linux-ARCH.tar.gz  ./bin/PROGRAM for each program, and
#                                    the links mount.ntfs-3g,
#                                    mount.lowntfs-3g and mkfs.ntfs
#   ntfs-3g-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   ntfs-3g-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

# The FUSE driver, the programs of ntfsprogs, the extras and the
# quarantined programs of upstream (the owner, 2026-12-03, "Features and
# targets"). ntfsdecrypt is not here (README.md, "Features").
fuse="ntfs-3g lowntfs-3g ntfs-3g.probe"
progs="mkntfs ntfscp ntfscat ntfsls ntfsinfo ntfsfix ntfsclone ntfsresize ntfslabel ntfsundelete
    ntfscluster ntfscmp ntfswipe ntfstruncate ntfsrecover ntfsusermap ntfssecaudit
    ntfsdump_logfile ntfsmftalloc ntfsmove ntfsck ntfsfallocate"
start
pkg_source
apply_patches

# NTFS-3G: the internal FUSE (libfuse-lite, no libfuse), no plugins (they
# need dlopen), no libuuid and no libhd (mkntfs makes a random GUID and
# reads the geometry of the device itself), no /etc/mtab. libtool links
# each program fully static with -all-static (make, not configure). GNU
# ld writes the map of each link to /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --exec-prefix=/usr --with-fuse=internal --enable-ntfsprogs --enable-extras \
    --enable-quarantined --disable-crypto --disable-shared --enable-static --enable-really-static \
    --disable-ldconfig --disable-plugins --enable-posix-acls --enable-xattr-mappings --without-uuid \
    --without-hd --disable-mtab || ac_fail
for d in FUSE_INTERNAL POSIXACLS XATTR_MAPPINGS; do
    grep -q "^#define $d 1" config.h || die "configure does not set $d"
done
make -j"$(nproc)" LDFLAGS="$LDFLAGS -all-static -Wl,-Map=/work/maps/"
make DESTDIR=/work/dst install
cd /
for p in $fuse $progs; do
    f=$(find /work/dst -type f -name "$p" | head -n1)
    [ -n "$f" ] || die "no program $p"
    # install -m 0755: no setuid bit.
    install -m 0755 "$f" "/work/stage/bin/$p"
done
# The links of the install of upstream (/sbin/mount.ntfs-3g and the
# others), relative in ./bin.
for l in mount.ntfs-3g:ntfs-3g mount.lowntfs-3g:lowntfs-3g mkfs.ntfs:mkntfs; do
    [ -L "/work/dst/sbin/${l%%:*}" ] || [ -L "/work/dst/usr/sbin/${l%%:*}" ] || die "upstream installs no link ${l%%:*}"
    ln -s "${l#*:}" "/work/stage/bin/${l%%:*}"
done
stage_check
b=/work/stage/bin
for p in ntfs-3g lowntfs-3g; do
    line=$($b/$p --version 2>&1 | head -n1)
    [ "$line" = "$p $PKG_VERSION integrated FUSE 28" ] || die "$p --version gives '$line'"
done
for p in ntfs-3g.probe $progs; do
    line=$("$b/$p" --version 2>&1 | grep -v '^$' | head -n1) || true
    case $line in
        "$p v$PKG_VERSION"* | "$b/$p v$PKG_VERSION"*) ;;
        "ntfssecaudit 1.5.0 : "*) [ "$p" = ntfssecaudit ] || die "$p --version gives '$line'" ;;
        *) die "$p --version gives '$line'" ;;
    esac
done
$b/ntfssecaudit --version 2>&1 | grep -q "ntfssecaudit v$PKG_VERSION " || die "ntfssecaudit gives no version $PKG_VERSION"
# A file system in a file: mkntfs, ntfscp in, ntfscat out.
truncate -s 64M /work/img
$b/mkntfs -q -F -f -L TST /work/img
printf 'static-pkgs ntfs-3g\n' > /work/in.txt
$b/ntfscp -q /work/img /work/in.txt in.txt
$b/ntfscat /work/img in.txt > /work/out.txt
cmp /work/in.txt /work/out.txt || die "ntfscat does not give the file of ntfscp"
[ "$($b/ntfslabel /work/img)" = TST ] || die "ntfslabel does not read the label"
pack ntfs-3g /work/stage
linked
finish
