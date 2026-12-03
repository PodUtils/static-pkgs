#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of 7zip on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/7zip/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/7zz, a static ELF file that reports the version
# of pkg.toml (in the second line: the first line is empty). 7zz packs a
# directory and unpacks it in the formats 7z (with AES and a password),
# zip, tar, xz and bzip2, and tests each archive. It reports its version
# in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members 7zip ./bin/7zz
ck_static
z=$root/bin/7zz
"$z" i > "$work/i.txt"
line=$(grep '^7-Zip' "$work/i.txt" | head -n1)
case $line in "7-Zip (z) $version "*) ;; *) die "7zz gives '$line', not 7-Zip (z) $version" ;; esac
echo "check: 7zz: $line"
t=$work/t
mkdir -p "$t/d/e"
head -c 300000 /dev/urandom > "$t/d/f"
echo hello > "$t/d/e/g"
for f in 7z zip tar; do
    "$z" a -bd -t"$f" "$work/a.$f" "$t/d" > /dev/null
    "$z" t -bd "$work/a.$f" > /dev/null || die "7zz t fails on the format $f"
    rm -rf "$work/x"
    "$z" x -bd -o"$work/x" "$work/a.$f" > /dev/null
    cmp -s "$work/x/d/f" "$t/d/f" || die "7zz does not round-trip the format $f"
    [ "$(cat "$work/x/d/e/g")" = hello ] || die "7zz loses d/e/g in the format $f"
done
"$z" a -bd -mhe=on -ptest "$work/enc.7z" "$t/d" > /dev/null
if "$z" t -bd -pwrong "$work/enc.7z" > /dev/null 2>&1; then
    die "7zz opens an encrypted archive with a wrong password"
fi
"$z" t -bd -ptest "$work/enc.7z" > /dev/null || die "7zz t fails on an encrypted archive"
for f in xz bzip2; do
    "$z" a -bd -t"$f" "$work/f.$f" "$t/d/f" > /dev/null
    rm -rf "$work/y"
    "$z" x -bd -o"$work/y" "$work/f.$f" > /dev/null
    cmp -s "$work/y/f" "$t/d/f" || die "7zz does not round-trip the format $f"
done
echo "check: 7zz packs and unpacks 7z (with AES), zip, tar, xz and bzip2"
if command -v docker > /dev/null 2>&1; then
    tar -C "$root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/7zz i 2>&1 | grep '^7-Zip' | head -n1) || true
    case $line in "7-Zip (z) $version "*) ;; *) die "7zz in a scratch container gives '$line'" ;; esac
    echo "check: /bin/7zz in a scratch container: $line"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
ck_end
