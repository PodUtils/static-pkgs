#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of rlwrap on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/rlwrap/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/rlwrap, a static ELF. rlwrap reports the version
# of pkg.toml and runs a command when stdin is not a terminal. rlwrap
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members rlwrap ./bin/rlwrap
ck_static
b=$root/bin
ck_line "rlwrap $version" "$b/rlwrap" --version
[ "$(echo static | "$b/rlwrap" cat 2> /dev/null)" = static ] || die "rlwrap does not run cat"
echo "check: rlwrap runs a command"
ck_scratch "rlwrap $version" /bin/rlwrap --version
ck_end
