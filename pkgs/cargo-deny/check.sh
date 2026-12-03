#!/bin/sh
# The check of a mirror package (scripts/mirror-check.sh).
#
#   CHECK_STATIC=PATH sh pkgs/NAME/check.sh DIST RELEASE ARCH
here=$(cd "$(dirname "$0")" && pwd)
exec sh "$here/../../scripts/mirror-check.sh" "$here" "$@"
