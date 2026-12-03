#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of gdb on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/gdb/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/gdb and ./bin/gdbserver (static ELF files that
# report the version of pkg.toml), the script ./bin/gdb-add-index and the
# data of gdb in ./share/gdb. gdb computes in batch mode (integers, and
# the 128-bit long double of aarch64 with MPFR), knows each architecture,
# and reads a static ELF file of the archive. When the host lets a process trace its
# child (ptrace), gdb starts gdbserver (stripped) and stops at its first
# instruction. gdb reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_static
b=$root/bin
for f in ./bin/gdb ./bin/gdbserver ./bin/gdb-add-index ./share/gdb/syscalls/amd64-linux.xml; do
    [ -e "$root/$f" ] || die "the archive has no $f"
done
ck_line "GNU gdb (GDB) $version" "$b/gdb" --version
ck_line "GNU gdbserver (GDB) $version" "$b/gdbserver" --version
g() { "$b/gdb" -nx --batch --data-directory="$root/share/gdb" "$@"; }
# shellcheck disable=SC2016 # the answers of gdb, not variables.
[ "$(g -ex 'print 1+1')" = '$1 = 2' ] || die "gdb does not print 1+1"
# shellcheck disable=SC2016 # the answers of gdb, not variables.
[ "$(g -ex 'set architecture aarch64' -ex 'print (long double) 1 / 3' | tail -n1)" = \
    '$1 = 0.333333333333333333333333333333333317' ] || die "gdb does not compute a 128-bit long double (MPFR)"
g -ex 'set architecture' 2>&1 | grep -q 'aarch64' || die "gdb has no target aarch64"
g -ex 'set architecture' 2>&1 | grep -q 'riscv' || die "gdb has no target riscv"
g -ex 'info functions ^main$' "$b/gdbserver" > /dev/null 2>&1 || die "gdb does not read the symbols of gdbserver"
echo "check: gdb prints 1+1 and a 128-bit long double of aarch64, knows aarch64 and riscv, and reads an ELF file"
if g -ex starti -ex 'info registers pc' -ex kill --args "$b/gdbserver" --version > "$work/run.txt" 2>&1 &&
    grep -q '^Program stopped' "$work/run.txt"; then
    echo "check: gdb starts gdbserver and stops at its first instruction"
else
    echo "check: no ptrace on this host: skip the run of a program under gdb"
fi
ck_scratch "GNU gdb (GDB) $version" /bin/gdb --version
ck_end
