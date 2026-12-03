#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of xdotool on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/xdotool/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/xdotool, a static ELF file that reports the
# version of pkg.toml. With no X server (no DISPLAY), xdotool tells that
# it cannot open the display. When the host has Xvfb, xdotool moves the
# mouse of a virtual X server and reads its place again, and reads the
# geometry of the display. xdotool reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members xdotool ./bin/xdotool
ck_static
x=$root/bin/xdotool
ck_line "xdotool version $version" "$x" version
if env -u DISPLAY "$x" getmouselocation > "$work/out.txt" 2>&1; then die "xdotool runs with no display"; fi
grep -qi "can't open display\|cannot open display\|failed creating new xdo" "$work/out.txt" ||
    die "xdotool with no display gives '$(cat "$work/out.txt")'"
echo "check: xdotool with no X server: $(head -n1 "$work/out.txt")"
if command -v Xvfb > /dev/null 2>&1; then
    Xvfb :94 -screen 0 800x600x24 -nolisten tcp > /dev/null 2>&1 &
    xv=$!
    sleep 2
    # One process: Xvfb resets (and puts the pointer at the centre) when
    # its last client goes.
    got=$(DISPLAY=:94 "$x" mousemove 123 45 sleep 0.3 getmouselocation --shell | grep -E '^[XY]=' | tr '\n' ' ')
    geo=$(DISPLAY=:94 "$x" getdisplaygeometry)
    kill "$xv" 2> /dev/null || true
    [ "$got" = "X=123 Y=45 " ] || die "xdotool moves the mouse to '$got'"
    [ "$geo" = "800 600" ] || die "xdotool gives the geometry '$geo'"
    echo "check: xdotool moves the mouse of Xvfb and reads the geometry 800x600"
else
    echo "check: no Xvfb: skip the test with an X server"
fi
ck_scratch "xdotool version $version" /bin/xdotool version
ck_end
