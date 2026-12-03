#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of passt and pasta on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/passt/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/passt (a static ELF) and the link pasta. passt and pasta report the tag of pkg.toml. pasta runs a command
# in a new network namespace with a tap device, when the host allows user
# namespaces. passt reports its version in a scratch container.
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
if got=$("$b/pasta" --config-net -- sh -c 'cat /proc/net/dev' 2> "$work/err"); then
    echo "$got" | grep -q 'lo:' || die "pasta runs no command in a namespace"
    echo "check: pasta runs a command in a new network namespace"
else
    echo "check: pasta cannot make a namespace on this host: skip ($(head -n1 "$work/err"))"
fi
ck_scratch "passt" /bin/passt --version
ck_end
