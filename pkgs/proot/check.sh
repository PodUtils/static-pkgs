#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of proot on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/proot/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/proot and ./bin/care, static ELF files; proot
# reports the version of pkg.toml (in the last line of -V: the first
# lines are a logo). proot binds a directory (-b), gives the uid 0 (-0),
# and runs care of the archive in a new, empty root (-r, -b). care
# records a command in an archive, and the archive has re-execute.sh.
# proot traces with ptrace: the check runs these tests only when proot
# runs `true` on the host. proot reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members proot ./bin/proot ./bin/care
ck_static
b=$root/bin
"$b/proot" -V | grep -q "[[:space:]]$version\$" || die "proot -V does not give $version"
"$b/care" -V | grep -q '[[:space:]]2\.[0-9.]*$' || die "care -V gives no version"
echo "check: proot $version and care $("$b/care" -V | grep -o '[[:space:]]2\.[0-9.]*$' | tr -d ' ')"
if "$b/proot" true 2> /dev/null; then
    mkdir -p "$work/t"
    echo hello > "$work/t/f"
    [ "$("$b/proot" -b "$work/t:/mnt" cat /mnt/f)" = hello ] || die "proot -b does not bind a directory"
    [ "$("$b/proot" -0 id -u)" = 0 ] || die "proot -0 does not give the uid 0"
    mkdir -p "$work/r"
    "$b/proot" -r "$work/r" -w / -b "$b:/b" /b/care -V 2> /dev/null | grep -q '[[:space:]]2\.[0-9.]*$' ||
        die "proot -r does not run a program in a new root"
    (cd "$work" && "$b/care" -o "$work/c.tar.gz" cat "$work/t/f" > /dev/null 2>&1) || die "care fails"
    tar -tzf "$work/c.tar.gz" | grep -q 're-execute.sh' || die "the archive of care has no re-execute.sh"
    echo "check: proot -b, -0 and -r, and care, run on the host"
else
    echo "check: proot cannot trace on this host (ptrace): skip the tests of a run"
fi
if command -v docker > /dev/null 2>&1; then
    tar -C "$root" -cf - . | docker import - "$image" > /dev/null
    docker run --rm --network none "$image" /bin/proot -V 2>&1 | grep -q "[[:space:]]$version\$" ||
        die "proot -V in a scratch container does not give $version"
    echo "check: /bin/proot -V in a scratch container gives $version"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
ck_end
