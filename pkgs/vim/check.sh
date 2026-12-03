#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of Vim on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/vim/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/vim and xxd, each a static ELF, and the links
# vi, view, ex, rvim, rview and vimdiff. vim reports the version of
# pkg.toml (the patch number), the huge features with the terminal and
# ACLs, and no GUI. vim sorts a file in Ex mode; xxd dumps and reverts.
# vim reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members vim ./bin/vim ./bin/xxd ./bin/vi ./bin/view ./bin/ex ./bin/rvim ./bin/rview ./bin/vimdiff
ck_static
b=$root/bin
ck_line "VIM - Vi IMproved ${version%.*}" "$b/vim" --version
ck_line "VIM - Vi IMproved ${version%.*}" "$b/vi" --version
"$b/vim" --version > "$work/v.txt"
grep -q "Included patches: 1-${version##*.}$" "$work/v.txt" || die "vim is not $version"
grep -q '^Huge version without GUI' "$work/v.txt" || die "vim is not the huge version without GUI"
for f in +terminal +channel +job +acl +multi_byte +netbeans_intg +spell +syntax +folding; do
    grep -q -- "$f " "$work/v.txt" || grep -q -- "$f\$" "$work/v.txt" || die "vim has no $f"
done
printf 'b\na\n' > "$work/f"
"$b/vim" -Es -N -u NONE -c sort -c wq "$work/f"
[ "$(tr -d '\n' < "$work/f")" = ab ] || die "vim -Es does not sort a file"
[ "$(echo abc | "$b/xxd" -p)" = 6162630a ] || die "xxd -p fails"
[ "$(echo 6162630a | "$b/xxd" -r -p)" = abc ] || die "xxd -r fails"
echo "check: vim has the huge features; vim -Es sorts a file; xxd dumps and reverts"
ck_scratch "VIM - Vi IMproved ${version%.*}" /bin/vim --version
ck_end
