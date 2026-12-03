#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of dash on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/dash/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/dash, a static ELF. dash reports the version of
# pkg.toml (the patch of pkg.toml adds --version). dash runs arithmetic,
# functions, a here-document, a pipe and a trap, and has line editing
# (set -o vi). dash reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members dash ./bin/dash
ck_static
b=$root/bin
ck_line "dash $version" "$b/dash" --version
[ "$("$b/dash" -c 'x=4; echo $((x * 3))')" = 12 ] || die "dash arithmetic fails"
[ "$("$b/dash" -c 'f() { echo "a$1"; }; f b | tr a-z A-Z')" = AB ] || die "dash function and pipe fail"
[ "$("$b/dash" -c 'cat <<E
x$((1+1))
E')" = x2 ] || die "dash here-document fails"
[ "$("$b/dash" -c 'trap "echo t" EXIT; true')" = t ] || die "dash trap fails"
"$b/dash" -c 'set -o vi && set -o emacs' || die "dash has no line editing"
echo "check: dash runs arithmetic, functions, pipes, here-documents, traps and set -o vi"
ck_scratch "dash $version" /bin/dash --version
ck_end
