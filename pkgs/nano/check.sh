#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU nano on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/nano/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/nano, a static ELF, and the link rnano. nano
# reports the version of pkg.toml and the features of a full build. nano
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members nano ./bin/nano ./bin/rnano
ck_static
b=$root/bin
ck_line "GNU nano, version $version" "$b/nano" --version
ck_line "GNU nano, version $version" "$b/rnano" --version
"$b/nano" --version > "$work/v.txt"
grep -q -- '--enable-utf8' "$work/v.txt" || die "nano has no UTF-8"
off=$(sed -n 's/.*Compiled options://p' "$work/v.txt" | tr ' ' '\n' | grep -e '^--disable-' -e '^--enable-tiny' |
    grep -v -e '^--disable-libmagic$' -e '^--disable-nls$' || true)
[ -z "$off" ] || die "nano is built with $off"
"$b/nano" --help | grep -q -- '--syntax' || die "nano --help has no --syntax"
echo "check: nano has UTF-8 and each feature but libmagic and NLS"
ck_scratch "GNU nano, version $version" /bin/nano --version
ck_end
