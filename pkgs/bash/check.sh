#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU bash on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/bash/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/bash, a static ELF that reports bash 5.3 with
# the patch level of pkg.toml. bash runs arrays, associative arrays,
# arithmetic, a pipe, process substitution and job control. bash reports
# its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members bash ./bin/bash
ck_static
s=$root/bin/bash
v="version ${version%.*}.${version##*.}(1)-release"
ck_line "$v" "$s" --version
# shellcheck disable=SC2016 # bash expands the words.
got=$("$s" -c 'a=(x y z); declare -A m=([k]=v); r=$(( 6 * 7 )); n=$(printf "1\n2\n" | wc -l); read -r l < <(echo p); sleep 0 & wait $!; echo "${a[2]}${m[k]}$r$n$l"')
[ "$got" = zv422p ] || die "bash gives '$got'"
echo "check: bash runs arrays, arithmetic, a pipe, process substitution and a job"
ck_scratch "$v" /bin/bash --version
ck_end
