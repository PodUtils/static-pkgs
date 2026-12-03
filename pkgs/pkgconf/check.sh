#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of pkgconf on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/pkgconf/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/pkgconf, a static ELF, and the link pkg-config.
# pkgconf reports the version of pkg.toml, and reads the flags and the
# version of a .pc file of a test. pkgconf reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members pkgconf ./bin/pkgconf ./bin/pkg-config
ck_static
b=$root/bin
ck_line "$version" "$b/pkgconf" --version
ck_line "$version" "$b/pkg-config" --version
mkdir -p "$work/pc"
printf 'Name: t\nDescription: t\nVersion: 1.2\nRequires.private: u\nCflags: -I/x\nLibs: -L/y -lt\n' > "$work/pc/t.pc"
printf 'Name: u\nDescription: u\nVersion: 3\nLibs: -lu\n' > "$work/pc/u.pc"
[ "$(PKG_CONFIG_PATH="$work/pc" "$b/pkg-config" --cflags --libs t)" = "-I/x -L/y -lt" ] || die "pkg-config fails"
[ "$(PKG_CONFIG_PATH="$work/pc" "$b/pkgconf" --static --libs t)" = "-L/y -lt -lu" ] || die "pkgconf --static fails"
PKG_CONFIG_PATH="$work/pc" "$b/pkgconf" --atleast-version=1.1 t || die "pkgconf --atleast-version fails"
echo "check: pkgconf reads flags, private requirements and the version"
ck_scratch "$version" /bin/pkgconf --version
ck_end
