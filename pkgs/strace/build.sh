#!/bin/sh
# shellcheck disable=SC2154,SC2034 # pkglib.sh sets tree, dir, deps and src.
# Build the static strace in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of strace and of each [[dep]]. /out/dist:
#   strace-RELEASE-linux-ARCH.tar.gz  ./bin/strace
#   strace-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   strace-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start
pkg_source

# strace: static, the decoders of each system call of the architecture.
# No personalities of other ABIs (mpers: musl has no multilib), no stack
# traces (-k needs libunwind or libdw). GNU ld writes the map of the link
# to /work/maps/strace.map.
cd "$tree"
./configure --prefix=/usr --enable-mpers=no --without-libunwind --without-libdw \
    --without-libselinux LDFLAGS="-static -Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)"
cd /
cp "$tree/src/strace" /work/stage/bin/strace
stage_check
b=/work/stage/bin
line=$($b/strace -V | head -n1)
[ "$line" = "strace -- version $PKG_VERSION" ] || die "strace -V gives '$line'"
# qemu-user has no ptrace (PTRACE_SETOPTIONS: Function not implemented):
# then the build skips the trace test; check.sh runs it where ptrace works.
if $b/strace -f -e trace=%file -o /work/trace.txt cat /etc/os-release > /dev/null 2> /work/strace.err; then
    grep -q '"/etc/os-release"' /work/trace.txt || die "strace does not trace the open of a file"
elif grep -q 'PTRACE_SETOPTIONS: Function not implemented' /work/strace.err; then
    say "no ptrace (qemu-user): skip the trace test"
else
    cat /work/strace.err >&2
    die "strace fails"
fi
pack strace /work/stage
linked
finish
