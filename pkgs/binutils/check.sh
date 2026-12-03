#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU Binutils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/binutils/check.sh DIST RELEASE ARCH
#
# The archive holds each program of Binutils in ./bin, each a static ELF,
# and the link ld.bfd. Each program reports the version of pkg.toml.
# as assembles a data object; nm, readelf, objdump, objcopy, ar, ranlib,
# size, strings, strip and ld (ld -r) run on it; objdump knows the
# targets of other machines. objdump reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members binutils ./bin/addr2line ./bin/ar ./bin/as ./bin/c++filt ./bin/elfedit ./bin/gprof ./bin/ld ./bin/nm ./bin/objcopy ./bin/objdump ./bin/ranlib ./bin/readelf ./bin/size ./bin/strings ./bin/strip ./bin/ld.bfd
ck_static
b=$root/bin
for p in addr2line ar as c++filt elfedit gprof ld ld.bfd nm objcopy objdump ranlib readelf size strings strip; do
    ck_line "(GNU Binutils) $version" "$b/$p" --version
done
printf '.data\n.globl pkgsym\npkgsym: .asciz "static-pkgs"\n' > "$work/t.s"
"$b/as" -o "$work/t.o" "$work/t.s" || die "as fails"
"$b/nm" "$work/t.o" | grep -q ' D pkgsym$' || die "nm fails"
"$b/readelf" -h "$work/t.o" | grep -q 'REL (Relocatable file)' || die "readelf fails"
"$b/objdump" -t "$work/t.o" | grep -q 'pkgsym' || die "objdump -t fails"
"$b/objcopy" --compress-debug-sections=zstd "$work/t.o" "$work/z.o" || die "objcopy fails"
"$b/ar" rcs "$work/libt.a" "$work/t.o" || die "ar fails"
"$b/ranlib" "$work/libt.a" || die "ranlib fails"
"$b/nm" -s "$work/libt.a" | grep -q 'pkgsym in t.o' || die "the archive has no index"
"$b/size" "$work/t.o" > /dev/null || die "size fails"
"$b/strings" "$work/t.o" | grep -q static-pkgs || die "strings fails"
"$b/ld" -r -o "$work/r.o" "$work/t.o" || die "ld -r fails"
"$b/strip" -o "$work/s.o" "$work/r.o" || die "strip fails"
[ "$("$b/c++filt" _ZN3foo3barEv)" = 'foo::bar()' ] || die "c++filt fails"
for t in elf64-x86-64 elf64-littleaarch64 elf32-littleriscv pei-x86-64 mach-o-arm64; do
    "$b/objdump" -i | grep -q "^$t\$" || die "objdump has no target $t"
done
echo "check: as, nm, readelf, objdump, objcopy, ar, ranlib, size, strings, ld -r, strip and c++filt run"
ck_scratch "GNU objdump (GNU Binutils) $version" /bin/objdump --version
ck_end
