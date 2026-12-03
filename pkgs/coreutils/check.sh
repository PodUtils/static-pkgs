#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU coreutils on the host that built
# them.
#
#   CHECK_STATIC=PATH sh pkgs/coreutils/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/coreutils, a static ELF, and a link to it for
# each program (100 or more). Each program reports the version of
# pkg.toml. ls, cp, sort, sha256sum, factor (GMP), expr, date and chroot
# --help run. ls reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
a=$dist/coreutils-$release-linux-$arch.tar.gz
tar -tzvf "$a" | awk '$1 ~ /^l/ && $NF != "coreutils" { bad = 1 } END { exit bad }' ||
    die "a link of $a does not point to coreutils"
n=$(tar -tzf "$a" | grep -c '^\./bin/.')
[ "$n" -ge 100 ] || die "$a holds $n programs, not 100 or more"
[ "$(find "$root" -type f | wc -l)" = 1 ] || die "$a holds more than one file"
echo "check: $a holds ./bin/coreutils and $((n - 1)) links to it"
ck_static
b=$root/bin
for p in "$b"/*; do
    p=${p##*/}
    case $p in coreutils | '[' | test) continue ;; esac
    ck_line "coreutils) $version" "$b/$p" --version > /dev/null
done
echo "check: each program reports coreutils $version"
printf 'b\na\nc\n' > "$work/f"
[ "$("$b/sort" "$work/f" | "$b/tr" -d '\n')" = abc ] || die "sort and tr fail"
"$b/cp" "$work/f" "$work/g"
[ "$("$b/sha256sum" < "$work/f")" = "$("$b/sha256sum" < "$work/g")" ] || die "cp does not copy a file"
[ "$("$b/factor" 340282366920938463463374607431768211457)" = \
    "340282366920938463463374607431768211457: 59649589127497217 5704689200685129054721" ] || die "factor has no GMP"
[ "$("$b/expr" 123456789012345678901234567890 + 1)" = 123456789012345678901234567891 ] || die "expr has no GMP"
[ "$("$b/date" -u -d @0 +%Y)" = 1970 ] || die "date fails"
"$b/chroot" --help > /dev/null || die "chroot --help fails"
echo "check: sort, tr, cp, factor, expr, date and chroot run"
ck_scratch "ls (GNU coreutils) $version" /bin/ls --version
ck_end
