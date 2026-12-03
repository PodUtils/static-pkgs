#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree; pkg_source reads TREE_DIFF_OK.
# Build the static nc of LibreSSL (OpenBSD netcat, with TLS) in the pinned
# Alpine container (scripts/build.sh starts it). scripts/pkglib.sh has the
# common functions.
#
# Out: /out/source: the release tarball of LibreSSL, its signature and the
# patch. /out/dist:
#   netcat-RELEASE-linux-ARCH.tar.gz  ./bin/nc
#   netcat-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   netcat-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start cmake samurai
# The release tarball writes the date of the release into ChangeLog.
TREE_DIFF_OK=ChangeLog
pkg_source
apply_patches

# The cmake build of LibreSSL, as nixpkgs: ENABLE_NC builds nc with libtls,
# libssl and libcrypto of the same tree; OPENSSLDIR /etc/ssl (the default
# CA file of nc -c is /etc/ssl/cert.pem; -R gives another one). No tests.
# GNU ld writes the map of the link to /work/maps/nc.map.
cmake -S "$tree" -B /work/build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_FLAGS="$CFLAGS" -DCMAKE_EXE_LINKER_FLAGS="-static -Wl,-Map=/work/maps/" \
    -DBUILD_SHARED_LIBS=OFF -DENABLE_NC=ON -DLIBRESSL_TESTS=OFF -DOPENSSLDIR=/etc/ssl
cmake --build /work/build -j"$(nproc)" --target nc
install -m 0755 /work/build/apps/nc/nc /work/stage/bin/nc
stage_check
line=$(/work/stage/bin/nc --version)
[ "$line" = "nc (OpenBSD netcat) LibreSSL $PKG_VERSION" ] || die "nc --version gives '$line'"
pack netcat /work/stage
linked
finish
