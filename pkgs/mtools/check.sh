#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU mtools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/mtools/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/mtools (a static ELF, a multi-call binary), a
# symbolic link to it for each tool, and ./bin/mkmanifest. Each tool
# reports the version of pkg.toml. In an image file: mformat makes a FAT
# file system, mlabel sets its label, mmd makes a directory, mcopy copies
# files in and out, mdir and mtype read them, mren, mattrib, mdel and
# mdeltree change them, minfo and mshowfat read the file system.
# mcopy reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
links="mattrib mcat mcd mcopy mdel mdeltree mdir mdoctorfat mdu mformat minfo mlabel mmd mmount
mmove mpartition mrd mren mtype mtoolstest mshortname mshowfat mbadblocks mzip"
# shellcheck disable=SC2046 # one word for each member.
ck_members mtools ./bin/mtools ./bin/mkmanifest $(for p in $links; do echo "./bin/$p"; done)
ck_static
b=$root/bin
for p in $links; do
    [ "$(readlink "$b/$p")" = mtools ] || die "./bin/$p is not a link to mtools"
    ck_line "$p (GNU mtools) $version" "$b/$p" --version
done
ck_line "mtools (GNU mtools) $version" "$b/mtools" --version
ck_line "Mtools version $version," "$b/mkmanifest" -V
img=$work/fd.img
export MTOOLS_SKIP_CHECK=1
"$b/mformat" -C -f 1440 -v PODTEST -i "$img" :: || die "mformat fails"
"$b/minfo" -i "$img" :: | grep -q 'cluster size:' || die "minfo fails"
"$b/mlabel" -i "$img" ::NEWLABEL || die "mlabel fails"
"$b/mlabel" -s -i "$img" :: | grep -q NEWLABEL || die "mlabel does not set the label"
"$b/mmd" -i "$img" ::/DIR || die "mmd fails"
seq 1 20000 > "$work/big.txt"
printf 'hello mtools\n' > "$work/hello.txt"
"$b/mcopy" -i "$img" "$work/hello.txt" "$work/big.txt" ::/DIR/ || die "mcopy into the image fails"
"$b/mdir" -i "$img" ::/DIR | grep -qi 'big' || die "mdir does not list the file"
[ "$("$b/mtype" -i "$img" ::/DIR/hello.txt)" = "hello mtools" ] || die "mtype does not give the file"
"$b/mcopy" -i "$img" ::/DIR/big.txt "$work/out.txt" || die "mcopy out of the image fails"
cmp "$work/big.txt" "$work/out.txt" || die "the file out of the image is not the same"
"$b/mren" -i "$img" ::/DIR/hello.txt ::/DIR/hi.txt || die "mren fails"
"$b/mattrib" -i "$img" +r ::/DIR/hi.txt || die "mattrib fails"
"$b/mattrib" -i "$img" ::/DIR/hi.txt | grep -q 'R' || die "mattrib does not set the attribute"
"$b/mattrib" -i "$img" -r ::/DIR/hi.txt
"$b/mdel" -i "$img" ::/DIR/hi.txt || die "mdel fails"
"$b/mshowfat" -i "$img" ::/DIR/big.txt > /dev/null || die "mshowfat fails"
"$b/mdeltree" -i "$img" ::/DIR || die "mdeltree fails"
if "$b/mdir" -i "$img" ::/DIR > /dev/null 2>&1; then die "mdeltree does not remove the directory"; fi
echo "check: mformat, mlabel, mmd, mcopy, mdir, mtype, mren, mattrib, mdel, mshowfat and mdeltree run on an image"
ck_scratch "mcopy (GNU mtools) $version" /bin/mcopy --version
ck_end
