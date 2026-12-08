#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of passt and pasta on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/passt/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/passt (a static ELF) and the link pasta. passt and pasta report the tag of pkg.toml. pasta runs a command
# in a new network namespace with a tap device, when the host allows user
# namespaces, as the user and as root (ck_root). passt reports its version
# in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
if [ "$arch" = amd64 ]; then
    ck_members passt ./bin/passt ./bin/pasta ./bin/passt.avx2 ./bin/pasta.avx2
else
    ck_members passt ./bin/passt ./bin/pasta
fi
ck_static
b=$root/bin
tag=$(python3 -I "$here/../../scripts/pkg.py" get "$here" source.ref)
ck_line "passt $tag" "$b/passt" --version
ck_line "pasta $tag" "$b/pasta" --version
# The causes of a skip of pasta (the user and root): qemu-user runs pasta
# (it makes no namespaces), the host refuses a user namespace, or the user
# cannot open /dev/net/tun (mode 0600 or no device). Each other failure
# fails.
skip='Unable to create user namespace: Operation not permitted|Failed to open\(\) /dev/net/tun: (Permission denied|No such file or directory)'
emulate=$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)
if [ -n "$emulate" ]; then
    echo "check: qemu-$emulate runs pasta on this runner: skip pasta as the user"
elif got=$("$b/pasta" --config-net -- sh -c 'cat /proc/net/dev' 2> "$work/err"); then
    echo "$got" | grep -q 'lo:' || die "pasta runs no command in a namespace"
    echo "check: pasta runs a command in a new network namespace"
elif grep -Eq "^($skip)\$" "$work/err"; then
    echo "check: pasta cannot make a namespace on this host: skip ($(grep -E "^($skip)\$" "$work/err" | head -n1))"
else
    cat "$work/err" >&2
    die "pasta as the user fails"
fi
# pasta as root (T-024): it changes to nobody, then runs the command in a
# new network namespace. A skip has a cause above, or no root and no sudo
# (ck_root gives 77).
rc=0
if [ -n "$emulate" ]; then
    rc=emulated
else
    ck_root "$b/pasta" --config-net -- sh -c 'cat /proc/net/dev' > "$work/root.out" 2> "$work/root.err" || rc=$?
fi
if [ "$rc" = emulated ]; then
    echo "check: qemu-$emulate runs pasta on this runner: skip pasta as root"
elif [ "$rc" = 0 ]; then
    grep -q '^Started as root, will change to nobody\.$' "$work/root.err" || die "pasta as root does not change to nobody"
    grep -q 'lo:' "$work/root.out" || die "pasta as root runs no command in a namespace"
    echo "check: pasta as root changes to nobody and runs a command in a new network namespace"
elif [ "$rc" = 77 ] || grep -Eq "^($skip)\$" "$work/root.err"; then
    echo "check: pasta as root: skip ($(grep -E "^(check: |$skip)" "$work/root.err" | head -n1))"
else
    cat "$work/root.err" >&2
    die "pasta as root fails with exit $rc"
fi
ck_scratch "passt" /bin/passt --version
ck_end
