#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of moreutils on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/moreutils/check.sh DIST RELEASE ARCH
#
# The archive holds the C tools in ./bin, static ELF files. Each tool
# reports the version of pkg.toml (the patch of pkg.toml adds --version).
# Each tool does its work on a small input. sponge reports its version in
# a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
bins="errno ifdata ifne isutf8 lckdo mispipe parallel pee sponge"
# shellcheck disable=SC2046 # one word for each tool.
ck_members moreutils $(for t in $bins; do echo "./bin/$t"; done)
ck_static
b=$root/bin
for t in $bins; do
    ck_line "$t (moreutils) $version" "$b/$t" --version
done
printf 'b\na\n' > "$work/s"
sort "$work/s" | "$b/sponge" "$work/s"
[ "$(tr '\n' ' ' < "$work/s")" = "a b " ] || die "sponge fails"
[ -z "$("$b/ifne" echo x < /dev/null)" ] || die "ifne runs the command with no input"
[ "$(echo y | "$b/ifne" cat)" = y ] || die "ifne fails"
[ "$("$b/ifne" -n echo empty < /dev/null)" = empty ] || die "ifne -n fails"
printf 'abc\n' > "$work/u"
"$b/isutf8" -q "$work/u" || die "isutf8 refuses UTF-8"
printf 'a\377b\n' > "$work/u"
if "$b/isutf8" -q "$work/u"; then die "isutf8 accepts a byte that is not UTF-8"; fi
rc=0
"$b/mispipe" 'exit 3' cat || rc=$?
[ "$rc" = 3 ] || die "mispipe gives the exit $rc, not 3"
"$b/errno" ENOENT | grep -q '^ENOENT 2 ' || die "errno fails"
# T-023: parallel lost the output of done jobs in about 1 of 6 runs.
# Repeat the test, also with output on stderr after a delay.
i=0
while [ "$i" -lt 60 ]; do
    "$b/parallel" echo -- a b > "$work/p" || die "parallel fails"
    [ "$(sort "$work/p" | tr -d '\n')" = ab ] || die "parallel loses output in run $i"
    i=$((i + 1))
done
i=0
while [ "$i" -lt 30 ]; do
    # shellcheck disable=SC2016 # the shell of the job expands $0.
    "$b/parallel" sh -c 'sleep 0.01; echo "$0"; echo "e$0" >&2' -- a b c > "$work/p" 2> "$work/q" ||
        die "parallel fails with delayed output"
    [ "$(sort "$work/p" | tr -d '\n')" = abc ] || die "parallel loses delayed stdout in run $i"
    [ "$(sort "$work/q" | tr -d '\n')" = eaebec ] || die "parallel loses delayed stderr in run $i"
    i=$((i + 1))
done
"$b/lckdo" "$work/lock" true || die "lckdo fails"
[ "$(printf 'a\nb\n' | "$b/pee" 'wc -l' cat | tr -d ' ' | sort | tr '\n' ' ')" = "2 a b " ] || die "pee fails"
"$b/ifdata" -e lo || die "ifdata finds no interface lo"
echo "check: sponge, ifne, isutf8, mispipe, errno, parallel, lckdo, pee and ifdata do their work"
ck_scratch "sponge (moreutils) $version" /bin/sponge --version
ck_end
