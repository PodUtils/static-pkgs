#!/bin/sh
# The check of the mirror package zig (scripts/mirror-check.sh), and a
# functional test with the lib/ of the archive: zig cc compiles a C
# program (static, musl) and the program runs; zig build-exe compiles a
# Zig program and it runs; zig cc -c compiles for each architecture of
# the hosts, and readelf gives the machine of each object.
#
#   CHECK_STATIC=PATH sh pkgs/zig/check.sh DIST RELEASE ARCH
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
sh "$here/../../scripts/mirror-check.sh" "$here" "$@"
die() { echo "check: $*" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$1/zig-$2-linux-$3.tar.gz" -C "$work"
z=$work/bin/zig
[ -f "$work/lib/zig/std/std.zig" ] || die "the archive has no lib/zig/std/std.zig"
[ -f "$work/share/doc/zig/LICENSE" ] || die "the archive has no share/doc/zig/LICENSE"
export ZIG_GLOBAL_CACHE_DIR="$work/cache" ZIG_LOCAL_CACHE_DIR="$work/cache"
"$z" env | grep -qF ".lib_dir = \"$work/lib/zig\"" || die "zig env does not give the lib/zig of the archive"
cd "$work"
printf '#include <stdio.h>\nint main(void) { printf("hello c\\n"); return 0; }\n' > hello.c
# native-linux-musl: the libc of zig. With the native target, zig reads the
# headers of the system of the runner (glibc of Ubuntu); under qemu-user
# the architecture of the runner is not the architecture of zig.
# 32-bit ARM needs the ABI in full: zig has no libc for arm-linux-musl.
abi=musl
[ "$3" != armv7 ] || abi=musleabihf
"$z" cc -target "native-linux-$abi" -static -O2 -o hello-c hello.c || die "zig cc fails"
[ "$(./hello-c)" = "hello c" ] || die "the program of zig cc does not run"
printf 'const std = @import("std");\npub fn main() void {\n    std.debug.print("hello zig\\n", .{});\n}\n' > hello.zig
"$z" build-exe -O ReleaseSmall -femit-bin=hello-zig hello.zig || die "zig build-exe fails"
[ "$(./hello-zig 2>&1)" = "hello zig" ] || die "the program of zig build-exe does not run"
for t in x86_64-linux-musl:X86-64 aarch64-linux-musl:AArch64 riscv64-linux-musl:RISC-V \
    powerpc64le-linux-musl:PowerPC64 s390x-linux-musl:S/390 arm-linux-musleabihf:ARM x86-linux-musl:80386; do
    "$z" cc -target "${t%%:*}" -O2 -c -o "hello-${t%%:*}.o" hello.c || die "zig cc -target ${t%%:*} fails"
    readelf -h "hello-${t%%:*}.o" | grep -q "Machine: *.*${t#*:}" || die "hello-${t%%:*}.o is not for ${t#*:}"
done
echo "check: zig cc and zig build-exe make programs that run; zig cc -c compiles for 7 architectures"
