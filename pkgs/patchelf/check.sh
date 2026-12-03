#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of patchelf on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/patchelf/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/patchelf, a static ELF that reports the version
# of pkg.toml. patchelf reads the interpreter and sets and reads the rpath
# of a copy of a dynamic program of the host, when there is one. patchelf
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members patchelf ./bin/patchelf
ck_static
b=$root/bin
ck_line "patchelf $version" "$b/patchelf" --version
d=
for f in /bin/ls /usr/bin/ls /bin/sh /usr/bin/env; do
    if [ -f "$f" ] && "$b/patchelf" --print-interpreter "$f" > /dev/null 2>&1; then d=$f; break; fi
done
if [ -n "$d" ]; then
    cp "$d" "$work/p"
    "$b/patchelf" --set-rpath /opt/x "$work/p"
    [ "$("$b/patchelf" --print-rpath "$work/p")" = /opt/x ] || die "patchelf does not set the rpath"
    echo "check: patchelf sets and reads the rpath of a copy of $d"
else
    echo "check: no dynamic program on the host: skip the rpath test"
fi
ck_scratch "patchelf $version" /bin/patchelf --version
ck_end
