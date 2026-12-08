#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of squashfuse on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/squashfuse/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/squashfuse and ./bin/squashfuse_ll, static ELF
# files that report the version of pkg.toml and the version of libfuse 3.
# squashfuse_ll gives the options uid and gid (Apptainer reads them from
# its help text). A mount needs /dev/fuse and the right to mount: the
# check runs no mount. squashfuse_ll reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members squashfuse ./bin/squashfuse ./bin/squashfuse_ll
ck_static
b=$root/bin
for p in squashfuse squashfuse_ll; do
    ck_line "squashfuse $version " "$b/$p" --help
    "$b/$p" -V 2>&1 | grep -q '^FUSE library version 3\.' || die "$p gives no version of libfuse 3"
done
"$b/squashfuse_ll" --help 2>&1 | grep -q -- '-o uid=N' || die "squashfuse_ll has no option uid"
echo "check: squashfuse_ll gives the options uid and gid"
ck_scratch "squashfuse $version " /bin/squashfuse_ll --help
ck_end
