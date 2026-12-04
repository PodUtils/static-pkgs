#!/bin/sh
# Build util-linux-m-z: the build.sh of pkgs/util-linux, with the name
# util-linux-m-z (PKG_NAME). scripts/assemble.sh gives the bare assets of
# the programs m to z (bare of pkg.toml).
set -eu
[ -f /pkgs/util-linux/build.sh ] || { echo "util-linux-m-z: no /pkgs/util-linux/build.sh" >&2; exit 1; }
exec /bin/sh /pkgs/util-linux/build.sh
