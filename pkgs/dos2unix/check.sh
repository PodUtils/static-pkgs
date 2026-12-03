#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of dos2unix on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/dos2unix/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/dos2unix and unix2dos, each a static ELF, and the
# links mac2unix and unix2mac. Each program reports the version of
# pkg.toml. unix2dos and dos2unix convert line breaks both ways, and
# dos2unix converts UTF-16 to UTF-8. dos2unix reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members dos2unix ./bin/dos2unix ./bin/unix2dos ./bin/mac2unix ./bin/unix2mac
ck_static
b=$root/bin
ck_line "dos2unix $version " "$b/dos2unix" --version
ck_line "unix2dos $version " "$b/unix2dos" --version
ck_line "mac2unix $version " "$b/mac2unix" --version
ck_line "unix2mac $version " "$b/unix2mac" --version
printf 'a\nb\n' > "$work/f"
"$b/unix2dos" -q "$work/f"
[ "$(od -An -c "$work/f" | tr -d ' \n')" = 'a\r\nb\r\n' ] || die "unix2dos fails"
"$b/dos2unix" -q "$work/f"
[ "$(od -An -c "$work/f" | tr -d ' \n')" = 'a\nb\n' ] || die "dos2unix fails"
printf '\377\376a\000\r\000\n\000' > "$work/u"
"$b/dos2unix" -q "$work/u"
[ "$(cat "$work/u")" = a ] || die "dos2unix does not convert UTF-16"
echo "check: unix2dos and dos2unix convert line breaks and UTF-16"
ck_scratch "dos2unix $version " /bin/dos2unix --version
ck_end
