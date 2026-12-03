#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static 7zz of 7-Zip in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source tarball of 7-Zip. /out/dist:
#   7zip-RELEASE-linux-ARCH.tar.gz      ./bin/7zz
#   7zip-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   7zip-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start g++
# The source. pkg_source of pkglib.sh does not fit: the tarball of 7-Zip
# has no top directory, and its text files have CRLF line ends (the git
# tree has LF). The tag is the commit; each file of the commit is in the
# tarball with the same text, but the line ends.
git_fetch "$PKG_SOURCE_REPO" "$PKG_SOURCE_REF"
tag_check "$PKG_SOURCE_REF" "$PKG_SOURCE_COMMIT" ""
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
s_name=$(basename "$PKG_SOURCE_TARBALL")
download "$PKG_SOURCE_TARBALL" "$PKG_SOURCE_TARBALL_SHA256" "/out/source/$s_name"
tree=$src/7zip-$PKG_VERSION
mkdir -p "$tree" /work/tree
tar -xf "/out/source/$s_name" -C "$tree"
[ -f "$tree/CPP/7zip/Bundles/Alone2/makefile.gcc" ] || die "$s_name has no CPP/7zip/Bundles/Alone2"
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
rc=0
diff -rq --strip-trailing-cr --no-dereference /work/tree "$tree" > /work/tree.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of the commit and the tarball failed with exit $rc"
if grep -v '^Only in ' /work/tree.diff; then
    die "the tarball and the commit $PKG_SOURCE_COMMIT differ (above)"
fi
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it is in $s_name with the same text"
rm -rf /work/git /work/tree

# 7zz (Bundles/Alone2): each format and codec of 7-Zip in one program,
# with no assembler (the C code of each codec). The link is static;
# GNU ld writes the map to /work/maps/7zz.map.
make -C "$tree/CPP/7zip/Bundles/Alone2" -f makefile.gcc -j"$(nproc)" CC=gcc CXX=g++ \
    LDFLAGS_STATIC_3="-static -Wl,-Map=/work/maps/7zz.map"
install -m 0755 "$tree/CPP/7zip/Bundles/Alone2/_o/7zz" /work/stage/bin/7zz
stage_check
b=/work/stage/bin
$b/7zz i > /work/i.txt
grep -q "^7-Zip (z) $PKG_VERSION " /work/i.txt || die "7zz does not report 7-Zip (z) $PKG_VERSION"
for f in 7z zip tar xz gzip bzip2 Rar5 Rar iso wim; do
    grep -qi "[[:space:]]${f}[[:space:]]" /work/i.txt || die "7zz has no format $f"
done
mkdir -p /work/t/d
head -c 300000 /dev/urandom > /work/t/d/f
for f in 7z zip tar; do
    $b/7zz a -bd -t"$f" "/work/a.$f" /work/t/d > /dev/null
    rm -rf /work/x
    $b/7zz x -bd -o/work/x "/work/a.$f" > /dev/null
    cmp -s /work/x/d/f /work/t/d/f || die "7zz does not round-trip the format $f"
done
pack 7zip /work/stage
linked
finish
