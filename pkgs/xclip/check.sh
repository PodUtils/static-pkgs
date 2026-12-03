#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of xclip on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/xclip/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/xclip, a static ELF file that reports the
# version of pkg.toml, and the scripts xclip-copyfile, xclip-cutfile and
# xclip-pastefile. With no X server (no DISPLAY), xclip tells that it
# cannot open the display. When the host has Xvfb, xclip copies a text
# to the clipboard of a virtual X server and pastes it again. xclip
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members xclip ./bin/xclip ./bin/xclip-copyfile ./bin/xclip-cutfile ./bin/xclip-pastefile
ck_static
x=$root/bin/xclip
ck_line "xclip version $version" "$x" -version
if env -u DISPLAY "$x" -o > "$work/out.txt" 2>&1; then die "xclip runs with no display"; fi
grep -qi "can't open display\|cannot open display" "$work/out.txt" ||
    die "xclip with no display gives '$(cat "$work/out.txt")'"
echo "check: xclip with no X server: $(head -n1 "$work/out.txt")"
if command -v Xvfb > /dev/null 2>&1; then
    Xvfb :93 -nolisten tcp > /dev/null 2>&1 &
    xv=$!
    sleep 2
    echo "hello clipboard" | DISPLAY=:93 "$x" -selection clipboard -loops 1 &
    sleep 1
    got=$(DISPLAY=:93 "$x" -selection clipboard -o)
    kill "$xv" 2> /dev/null || true
    [ "$got" = "hello clipboard" ] || die "xclip pastes '$got'"
    echo "check: xclip copies and pastes the clipboard of Xvfb"
else
    echo "check: no Xvfb: skip the test with an X server"
fi
ck_scratch "xclip version $version" /bin/xclip -version
ck_end
