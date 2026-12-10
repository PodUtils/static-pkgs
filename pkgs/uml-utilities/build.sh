#!/bin/sh
# shellcheck disable=SC2154 # pkglib2.sh sets tree.
# Build the static uml-utilities in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; pkg_source_tarball of scripts/pkglib2.sh gets the source
# with no tag; apply_patches applies the patches of pkg.toml.
#
# Out: /out/source: the tarball of upstream, the tarball of the Debian
# patches, and each patch of patches/. /out/dist:
#   uml-utilities-RELEASE-linux-ARCH.tar.gz  ./bin/uml_mconsole,
#     ./bin/uml_moo, ./bin/uml_mkcow, ./bin/tunctl, ./bin/uml_switch
#   uml-utilities-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   uml-utilities-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source

# The Debian patch for the five programs (pkg.toml, [[dep]]
# uml-utilities-debian): fix-build-gcc14-2.patch (moo/cow_sys.h). Then
# the patches of patches/ in the order of pkg.toml.
dep_fetch uml-utilities-debian
mkdir -p /work/debian
tar -xJf "/out/source/$(dep_get uml-utilities-debian asset)" -C /work/debian
d_p=fix-build-gcc14-2.patch
grep -qx "$d_p" /work/debian/debian/patches/series || die "debian/patches/series has no $d_p"
(cd "$tree" && git apply --whitespace=nowarn "/work/debian/debian/patches/$d_p") || die "the Debian patch $d_p does not apply"
say "the Debian patch $d_p applies"
apply_patches

# The programs: the Makefile of each directory, with -static. lib/ is
# libuml.a (send_fd of uml_mconsole). The other directories (jail,
# humfsify, port-helper, uml_net, watchdog, umlfs) are not built: README.md
# gives the reason. GNU ld writes the map of each link to
# /work/maps/PROGRAM.map.
f="$CFLAGS -Wall -static -Wl,-Map=/work/maps/"
for d in lib moo tunctl uml_switch mconsole; do
    make -C "$tree/$d" -j"$(nproc)" CC=gcc CFLAGS="$f"
done
progs="uml_mconsole uml_moo uml_mkcow tunctl uml_switch"
install -m 0755 "$tree/mconsole/uml_mconsole" "$tree/moo/uml_moo" "$tree/moo/uml_mkcow" \
    "$tree/tunctl/tunctl" "$tree/uml_switch/uml_switch" /work/stage/bin/
stage_check
b=/work/stage/bin
for p in $progs; do
    line=$("$b/$p" --version)
    [ "$line" = "$p (uml-utilities) $PKG_VERSION" ] || die "$p --version gives '$line'"
done
say "each program reports $PKG_VERSION"
# A COW with no written sector: uml_moo gives the backing file again.
head -c 65536 /dev/urandom > /work/back.img
$b/uml_mkcow /work/cow.img /work/back.img || die "uml_mkcow fails"
$b/uml_moo /work/cow.img /work/merged.img || die "uml_moo fails"
cmp /work/back.img /work/merged.img || die "uml_moo does not give the backing file"
pack uml-utilities /work/stage
linked
finish
