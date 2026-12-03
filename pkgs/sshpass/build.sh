#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree.
# Build the static sshpass in the pinned Alpine container (scripts/build.sh
# starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the release tarball of upstream. /out/dist:
#   sshpass-RELEASE-linux-ARCH.tar.gz  ./bin/sshpass
#   sshpass-RELEASE-linux-ARCH.linked.txt  each input file of the link
#   sshpass-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source

# The configure flags of soarpkgs, with GCC and GNU ld (the map of the
# link goes to /work/maps/sshpass.map).
cd "$tree"
./configure --prefix=/usr --disable-shared --enable-static --enable-year2038 \
    LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
install -m 0755 "$tree/sshpass" /work/stage/bin/sshpass
stage_check
line=$(/work/stage/bin/sshpass -V | head -n1)
[ "$line" = "sshpass $PKG_VERSION" ] || die "sshpass -V gives '$line'"
# shellcheck disable=SC2016 # the shell of the test expands $p.
got=$(/work/stage/bin/sshpass -p pw1 sh -c 'printf "Password: " > /dev/tty; read -r p < /dev/tty; echo "got $p"')
[ "$got" = "got pw1" ] || die "sshpass gives '$got', not 'got pw1'"
pack sshpass /work/stage
linked
finish
