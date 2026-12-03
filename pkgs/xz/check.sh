#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of xz on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/xz/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/xz, xzdec, lzmadec, lzmainfo (static ELF files)
# and the links unxz, xzcat, lzma, unlzma, lzcat. Each program reports the
# version of pkg.toml. xz compresses with threads, and each decoder gives
# the input again. xz reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members xz ./bin/xz ./bin/xzdec ./bin/lzmadec ./bin/lzmainfo ./bin/unxz ./bin/xzcat \
    ./bin/lzma ./bin/unlzma ./bin/lzcat
ck_static
b=$root/bin
for p in xz xzdec lzmadec lzmainfo unxz xzcat lzma unlzma lzcat; do
    ck_line "(XZ Utils) $version" "$b/$p" --version
done
head -c 3000000 /dev/urandom > "$work/f"
"$b/xz" -T0 -6 -c "$work/f" > "$work/f.xz"
"$b/unxz" -c "$work/f.xz" | cmp -s - "$work/f" || die "unxz does not give the input of xz"
"$b/xzdec" "$work/f.xz" | cmp -s - "$work/f" || die "xzdec does not give the input of xz"
"$b/lzma" -c "$work/f" | "$b/lzmadec" | cmp -s - "$work/f" || die "lzmadec does not give the input of lzma"
"$b/xz" -l "$work/f.xz" > /dev/null || die "xz -l fails"
echo "check: xz, unxz, xzdec, lzma and lzmadec round-trip 3 MB"
ck_scratch "(XZ Utils) $version" /bin/xz --version
ck_end
