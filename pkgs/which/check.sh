#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU which on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/which/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/which, a static ELF. which --version reports the
# version of pkg.toml. which finds a command in PATH (-a: each one), reads
# aliases (--read-alias), and exits 1 for a command that is not in PATH.
# which reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members which ./bin/which
ck_static
b=$root/bin
ck_line "GNU which v$version," "$b/which" --version
mkdir "$work/p1" "$work/p2"
printf '#!/bin/sh\n' > "$work/p1/tool"
cp "$work/p1/tool" "$work/p2/tool"
chmod 0755 "$work/p1/tool" "$work/p2/tool"
[ "$(PATH="$work/p1:$work/p2" "$b/which" tool)" = "$work/p1/tool" ] || die "which tool fails"
[ "$(PATH="$work/p1:$work/p2" "$b/which" -a tool | wc -l)" = 2 ] || die "which -a tool fails"
echo 'alias ll="ls -l"' | PATH="$work/p1" "$b/which" --read-alias ll | grep -q '^alias ll=' || die "which --read-alias fails"
rc=0
PATH="$work/p1" "$b/which" no-such-tool > /dev/null 2>&1 || rc=$?
[ "$rc" = 1 ] || die "which gives the exit $rc for a missing command, not 1"
echo "check: which finds a command (-a, --read-alias) and exits 1 for a missing command"
ck_scratch "GNU which v$version," /bin/which --version
ck_end
