#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of less on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/less/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/less and lessecho, each a static ELF. less
# reports the version of pkg.toml. less shows a file to a
# pipe, and with TERM=xterm-256color and no terminfo database. less
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members less ./bin/less ./bin/lessecho
ck_static
b=$root/bin
ck_line "less $version " "$b/less" --version
printf 'a\nb\nc\n' > "$work/f"
[ "$("$b/less" "$work/f" | tr -d '\n')" = abc ] || die "less does not copy a file to a pipe"
[ "$(TERMINFO_DIRS=/nonexistent TERM=xterm-256color "$b/less" -FX "$work/f" < /dev/null | tr -d '\n')" = abc ] ||
    die "less fails with no terminfo database"
[ "$("$b/lessecho" a b)" = "a b" ] || die "lessecho fails"
echo "check: less shows a file; lessecho runs"
ck_scratch "less $version " /bin/less --version
ck_end
