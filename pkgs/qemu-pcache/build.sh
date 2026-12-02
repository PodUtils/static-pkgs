#!/bin/sh
# Build qemu-pcache: the build of pkgs/qemu (mounted at /pkgs/qemu by
# scripts/build.sh) with the pkg.toml of this directory. That build checks
# the tarball of upstream, applies the patches of PKG_PATCHES (files of
# /recipe), and writes the assets of the targets of this pkg.toml.
set -eu
[ -f /pkgs/qemu/build.sh ] || { echo "qemu-pcache: no /pkgs/qemu/build.sh" >&2; exit 1; }
exec /bin/sh /pkgs/qemu/build.sh
