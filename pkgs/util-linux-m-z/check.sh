#!/bin/sh
# Check the assets of a build of util-linux-m-z: the check.sh of
# pkgs/util-linux, for the package util-linux-m-z (CK_PKGDIR).
#
#   CHECK_STATIC=PATH sh pkgs/util-linux-m-z/check.sh DIST RELEASE ARCH
set -eu
here=$(cd "$(dirname "$0")" && pwd)
CK_PKGDIR=$here exec sh "$here/../util-linux/check.sh" "$@"
