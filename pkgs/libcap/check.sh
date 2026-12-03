#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of libcap tools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/libcap/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/capsh, getcap, setcap and getpcaps, each a static
# ELF. Each tool reports the version of pkg.toml (the patch of pkg.toml
# adds --version). capsh prints and decodes capabilities, getpcaps shows
# the capabilities of a process, and (as root, on a file system with
# extended attributes) setcap and getcap set and read a file capability.
# capsh reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members libcap ./bin/capsh ./bin/getcap ./bin/setcap ./bin/getpcaps
ck_static
b=$root/bin
for p in capsh getcap setcap getpcaps; do
    ck_line "$p (libcap) $version" "$b/$p" --version
done
"$b/capsh" --print | grep -q '^Current:' || die "capsh --print fails"
"$b/capsh" --decode=0x3000 | grep -q 'cap_net_admin,cap_net_raw' || die "capsh --decode fails"
"$b/getpcaps" $$ 2>&1 | grep -q "$$" || die "getpcaps fails"
cp "$b/getcap" "$work/capfile"
if [ "$(id -u)" = 0 ] && "$b/setcap" cap_net_raw+ep "$work/capfile" 2> /dev/null; then
    "$b/getcap" "$work/capfile" | grep -q 'cap_net_raw=ep' || die "getcap does not read the capability"
    echo "check: setcap and getcap set and read a file capability"
else
    echo "check: no root or no extended attributes here: skip setcap and getcap on a file"
fi
echo "check: capsh --print, capsh --decode and getpcaps run"
ck_scratch "capsh (libcap) $version" /bin/capsh --version
ck_end
