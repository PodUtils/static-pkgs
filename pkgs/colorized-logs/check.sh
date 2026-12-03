#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of colorized-logs on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/colorized-logs/check.sh DIST RELEASE ARCH
#
# The archive holds the tools in ./bin, static ELF files, and lesstty, a
# symbolic link to pipetty. Each tool reports the version of pkg.toml (the
# patch of pkg.toml adds --version). Each tool does its work on a small
# input. ansi2txt reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
bins="ansi2html ansi2txt pipetty ttyrec2ansi"
# shellcheck disable=SC2046 # one word for each tool.
ck_members colorized-logs $(for t in $bins lesstty; do echo "./bin/$t"; done)
ck_static
b=$root/bin
[ "$(readlink "$b/lesstty")" = pipetty ] || die "lesstty is not a link to pipetty"
for t in $bins lesstty; do
    ck_line "$t (colorized-logs) $version" "$b/$t" --version
done
esc=$(printf '\033')
printf '%s[31mred%s[0m plain\n' "$esc" "$esc" > "$work/in"
[ "$("$b/ansi2txt" < "$work/in")" = "red plain" ] || die "ansi2txt fails"
"$b/ansi2html" < "$work/in" > "$work/out.html"
grep -q '<b class=RED>red</b> plain' "$work/out.html" || die "ansi2html fails"
[ "$("$b/pipetty" sh -c 'test -t 1 && echo tty')" = tty ] || die "pipetty gives no terminal"
# A ttyrec record: the time (8 bytes), the length 3 (little-endian), "abc".
printf '\000\000\000\000\000\000\000\000\003\000\000\000abc' > "$work/rec"
[ "$("$b/ttyrec2ansi" < "$work/rec")" = abc ] || die "ttyrec2ansi fails"
echo "check: ansi2txt, ansi2html, pipetty and ttyrec2ansi do their work"
ck_scratch "ansi2txt (colorized-logs) $version" /bin/ansi2txt --version
ck_end
