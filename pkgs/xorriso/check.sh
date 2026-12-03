#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU xorriso on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/xorriso/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/xorriso (a static ELF) and the symbolic links
# xorrisofs, osirrox and xorrecord to it. xorriso reports the version of
# pkg.toml and its extras (ACL, xattr, jigdo, zisofs, readline).
# xorrisofs makes an ISO 9660 image with Rock Ridge and Joliet; xorriso
# makes an image with MD5 and checks it; osirrox extracts it
# and gives back the same tree; xorriso changes the image. xorriso
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members xorriso ./bin/xorriso ./bin/xorrisofs ./bin/osirrox ./bin/xorrecord
ck_static
b=$root/bin
for l in xorrisofs osirrox xorrecord; do
    [ "$(readlink "$b/$l")" = xorriso ] || die "./bin/$l is not a link to xorriso"
done
ck_line "xorriso $version" "$b/xorriso" -version
"$b/xorriso" -list_extras all > "$work/extras.txt" 2>&1
for f in 'Local ACL' 'Local xattr' 'Jigdo files' zisofs Readline; do
    grep -Eq "^$f +: yes" "$work/extras.txt" || die "xorriso -list_extras gives no $f"
done
"$b/xorrisofs" -version 2>&1 | grep -q "xorriso $version" || die "xorrisofs does not report the version"
"$b/xorrecord" -version 2>&1 | grep -q "xorriso $version" || die "xorrecord does not report the version"
in=$work/in
mkdir -p "$in/sub/deep" "$work/out"
printf 'hello xorriso\n' > "$in/a.txt"
seq 1 50000 > "$in/sub/deep/n.txt"
ln -s ../a.txt "$in/sub/link"
"$b/xorrisofs" -quiet -R -J -V PODTEST -o "$work/t.iso" "$in" || die "xorrisofs fails"
"$b/xorriso" -indev "$work/t.iso" -pvd_info 2>&1 | grep -q 'PODTEST' || die "the image has not the volume id"
"$b/xorriso" -outdev "$work/m.iso" -md5 on -map "$in" / > /dev/null 2>&1 || die "xorriso -md5 on fails"
"$b/xorriso" -md5 on -indev "$work/m.iso" -check_md5 FAILURE -- 2>&1 | grep -q 'session data match recorded md5' || die "the MD5 of the image does not match"
"$b/xorriso" -indev "$work/t.iso" -find / -name n.txt 2>&1 | grep -q '/sub/deep/n.txt' || die "xorriso does not find a file"
"$b/osirrox" -indev "$work/t.iso" -extract / "$work/out" > /dev/null 2>&1 || die "osirrox -extract fails"
chmod -R u+w "$work/out"
diff -r --no-dereference "$in" "$work/out" || die "the tree of osirrox is not the input tree"
"$b/xorriso" -indev "$work/t.iso" -outdev "$work/t2.iso" -rm /a.txt -- -zisofs level=6 \
    -map "$in/sub/deep/n.txt" /z.txt -set_filter --zisofs /z.txt -- > /dev/null 2>&1 || die "xorriso cannot change the image"
"$b/xorriso" -indev "$work/t2.iso" -lsl / 2>&1 | grep -q 'z.txt' || die "the new image has no z.txt"
if "$b/xorriso" -indev "$work/t2.iso" -lsl / 2>&1 | grep -q 'a.txt'; then die "the new image has a.txt"; fi
"$b/osirrox" -indev "$work/t2.iso" -extract /z.txt "$work/z.txt" > /dev/null 2>&1 || die "osirrox cannot extract the zisofs file"
cmp "$in/sub/deep/n.txt" "$work/z.txt" || die "the zisofs file is not the same"
echo "check: xorrisofs makes an image; xorriso checks, finds and changes it (zisofs); osirrox extracts it"
ck_scratch "xorriso $version" /bin/xorriso -version
ck_end
