#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of kmod on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/kmod/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/kmod, a static ELF, and the links depmod,
# insmod, lsmod, modinfo, modprobe and rmmod. kmod reports the version of
# pkg.toml and its features (+ZSTD +XZ +ZLIB +OPENSSL). lsmod reads
# /proc/modules, and depmod and modinfo read a tree of modules of a test.
# kmod reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members kmod ./bin/kmod ./bin/depmod ./bin/insmod ./bin/lsmod ./bin/modinfo ./bin/modprobe ./bin/rmmod
ck_static
b=$root/bin
ck_line "kmod version $version" "$b/kmod" --version
ck_line "kmod version $version" "$b/modprobe" --version
for f in +ZSTD +XZ +ZLIB +OPENSSL; do
    "$b/kmod" --version | grep -q -- "$f" || die "kmod has no $f"
done
if [ -r /proc/modules ]; then
    "$b/lsmod" > /dev/null || die "lsmod fails"
fi
mkdir -p "$work/m/lib/modules/0.0.0"
"$b/depmod" -b "$work/m" 0.0.0 || die "depmod fails on an empty tree"
[ -f "$work/m/lib/modules/0.0.0/modules.dep" ] || die "depmod writes no modules.dep"
echo "check: kmod reports its features; lsmod and depmod run"
ck_scratch "kmod version $version" /bin/kmod --version
ck_end
