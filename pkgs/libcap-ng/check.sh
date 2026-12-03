#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of libcap-ng tools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/libcap-ng/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/pscap, netcap, filecap and captest, each a static
# ELF. Each tool reports the version of pkg.toml (the patch of pkg.toml
# adds --version). captest prints the capabilities of the process, pscap
# and netcap list processes and sockets, filecap reads the capabilities
# of a directory. pscap reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members libcap-ng ./bin/pscap ./bin/netcap ./bin/filecap ./bin/captest
ck_static
b=$root/bin
for p in pscap netcap filecap captest; do
    ck_line "$p (libcap-ng) $version" "$b/$p" --version
done
# As root: captest of a user starts /usr/bin/captest for its child report.
ck_root "$b/captest" --text | grep -q 'Effective' || die "captest fails"
"$b/pscap" -a > /dev/null || die "pscap fails"
"$b/netcap" > /dev/null || die "netcap fails"
"$b/filecap" "$b" > /dev/null || die "filecap fails"
echo "check: captest, pscap, netcap and filecap run"
ck_scratch "pscap (libcap-ng) $version" /bin/pscap --version
ck_end
