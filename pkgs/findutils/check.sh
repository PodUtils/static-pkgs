#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU findutils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/findutils/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/find, xargs, locate and frcode (static ELF
# files) and the script updatedb. find, xargs and locate report the
# version of pkg.toml. find finds files by name, type and size; xargs runs
# a command with -0 and -n. find reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members findutils ./bin/find ./bin/xargs ./bin/locate ./bin/frcode ./bin/updatedb
ck_static
b=$root/bin
for p in find xargs locate; do
    ck_line "$p (GNU findutils) $version" "$b/$p" --version
done
mkdir -p "$work/t/a/b"
echo x > "$work/t/a/b/f"
touch "$work/t/a/g"
[ "$("$b/find" "$work/t" -name f -type f -size -2k)" = "$work/t/a/b/f" ] || die "find does not find a file"
[ "$("$b/find" "$work/t" -type f -print0 | "$b/xargs" -0 -n 1 echo | wc -l)" = 2 ] || die "xargs -0 -n 1 fails"
head -n1 "$b/updatedb" | grep -q '^#! */bin/sh' || die "updatedb is not a sh script"
echo "check: find and xargs run"
ck_scratch "find (GNU findutils) $version" /bin/find --version
ck_end
