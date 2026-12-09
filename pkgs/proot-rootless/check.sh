#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of proot-rootless on the host that built
# them.
#
#   CHECK_STATIC=PATH sh pkgs/proot-rootless/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/proot-rootless, a static ELF file that reports
# the version 5.4.0-rootless.4 of upstream (pkg.toml writes it 5.4.0.4).
# proot-rootless binds a directory (-b) and gives the uid 0 (-0). Under
# -0, a chown keeps the owner and group in the extended attribute
# user.rootlesscontainers, and stat gives them; the file keeps its real
# owner. proot traces with ptrace: the check runs these tests only when
# proot-rootless runs `true` on the host, and the test of the chown only
# when the file system of the check has user extended attributes.
# proot-rootless reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members proot-rootless ./bin/proot-rootless
ck_static
p=$root/bin/proot-rootless
[ "$version" = 5.4.0.4 ] || die "pkg.toml gives $version: change the version of upstream in this check"
upver=5.4.0-rootless.4
"$p" -V | grep -q "[[:space:]]$upver\$" || die "proot-rootless -V does not give $upver"
echo "check: proot-rootless $upver"
if "$p" true 2> /dev/null; then
    mkdir -p "$work/t"
    echo hello > "$work/t/f"
    [ "$("$p" -b "$work/t:/mnt" cat /mnt/f)" = hello ] || die "proot-rootless -b does not bind a directory"
    [ "$("$p" -0 id -u)" = 0 ] || die "proot-rootless -0 does not give the uid 0"
    echo "check: proot-rootless -b and -0 run on the host"
    if python3 -I -c 'import os, sys; os.setxattr(sys.argv[1], "user.test", b"1")' "$work/t/f" 2> /dev/null; then
        real=$(stat -c %u:%g "$work/t/f")
        "$p" -0 chown 1234:5678 "$work/t/f"
        [ "$("$p" -0 stat -c %u:%g "$work/t/f")" = 1234:5678 ] || die "proot-rootless -0 does not keep the owner of a chown"
        [ "$(stat -c %u:%g "$work/t/f")" = "$real" ] || die "the chown under -0 changed the real owner"
        python3 -I -c 'import os, sys; os.getxattr(sys.argv[1], "user.rootlesscontainers")' "$work/t/f" ||
            die "the file has no attribute user.rootlesscontainers"
        echo "check: a chown under -0 is in user.rootlesscontainers (1234:5678), the real owner stays $real"
    else
        echo "check: the file system of the check has no user extended attributes: skip the test of the chown"
    fi
else
    echo "check: proot-rootless cannot trace on this host (ptrace): skip the tests of a run"
fi
if command -v docker > /dev/null 2>&1; then
    tar -C "$root" -cf - . | docker import - "$image" > /dev/null
    docker run --rm --network none "$image" /bin/proot-rootless -V 2>&1 | grep -q "[[:space:]]$upver\$" ||
        die "proot-rootless -V in a scratch container does not give $upver"
    echo "check: /bin/proot-rootless -V in a scratch container gives $upver"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
ck_end
