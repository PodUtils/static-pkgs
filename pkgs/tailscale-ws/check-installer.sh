#!/bin/sh
# Test the overlay installer of tailscale-ws under wine (T-039).
# check-windows.sh runs this file in the wine of the host or in the wine
# container of Alpine:
#
#   WINEPREFIX=DIR sh check-installer.sh SETUP X
#
# SETUP is tailscale-ws-RELEASE-windows-amd64-setup.exe, X the directory
# of the files of the zip. DIR is a new, empty wine prefix. The stock
# Tailscale is a fake: three small files "stock N NAME" in C:\tsw (N is
# the generation; a new N is an update of the stock Tailscale, the MSI).
# The prefix has no service Tailscale: net start fails, so each run of
# the installer and of the uninstaller gives the exit code 3.
set -eu
[ "$#" -eq 2 ] || { echo "usage: WINEPREFIX=DIR check-installer.sh SETUP X" >&2; exit 2; }
setup=$1 x=$2
: "${WINEPREFIX:?no WINEPREFIX}"
export WINEPREFIX WINEDEBUG=-all
names="tailscaled.exe tailscale.exe wintun.dll"
d=$WINEPREFIX/drive_c/tsw
env=$WINEPREFIX/drive_c/ProgramData/Tailscale/tailscaled-env.txt
m=$d/tailscale-ws-overlay.txt
fail() { echo "check: installer: $*" >&2; ls -l "$d" >&2 || true; cat "$m" >&2 || true; exit 1; }
wineboot -i > /dev/null 2>&1 || fail "wineboot -i fails"
mkdir -p "$d"

# stock N: the stock Tailscale of the generation N replaces the files.
stock() { for n in $names; do printf 'stock %s %s\n' "$1" "$n" > "$d/$n"; done; }
# run WANT PROGRAM ARG...: wine PROGRAM ARG... must give the exit code WANT.
run() {
    want=$1
    shift
    rc=0
    wine "$@" > /dev/null 2>&1 || rc=$?
    [ "$rc" = "$want" ] || fail "wine $* gives the exit code $rc, not $want"
}
# /D= and _?= must be the last argument. With _?=, the uninstaller runs
# in place and wine waits for it.
install() { run 3 "$setup" /S "$@" '/D=C:\tsw'; }
uninstall() { run 3 "$d/tailscale-ws-uninstall.exe" /S '_?=C:\tsw'; }
is_overlay() {
    for n in $names; do cmp -s "$x/$n" "$d/$n" || fail "$1: $n is not the file of the overlay"; done
    [ -f "$m" ] || fail "$1: no tailscale-ws-overlay.txt"
}
# is_stock CASE SUFFIX N: each NAME.SUFFIX is the stock file of the generation N.
is_stock() {
    for n in $names; do
        [ "$(cat "$d/$n$2" 2> /dev/null)" = "stock $3 $n" ] || fail "$1: $n$2 is not the stock file $3"
    done
}
no_prev() {
    for n in $names; do [ ! -e "$d/$n.prev" ] || fail "$1: $n.prev stays"; done
    [ ! -e "$m" ] || fail "$1: tailscale-ws-overlay.txt stays"
}

c="no stock Tailscale"
run 2 "$setup" /S '/D=C:\tsw'
c="first install"
stock 1
install /TS_PREFER_DERP_REGION=900
is_overlay "$c"
is_stock "$c" .prev 1
[ "$(tr -d '\r' < "$env")" = "TS_PREFER_DERP_REGION=900" ] || fail "$c: tailscaled-env.txt is not TS_PREFER_DERP_REGION=900"
c="a bad knob value"
run 2 "$setup" /S '/TS_PREFER_DERP_REGION=900&calc' '/D=C:\tsw'
is_overlay "$c"
is_stock "$c" .prev 1
c="reinstall over the overlay"
install
is_overlay "$c"
is_stock "$c" .prev 1
c="reinstall over a newer stock Tailscale"
stock 2
install
is_overlay "$c"
is_stock "$c" .prev 2
c="uninstall of the overlay"
uninstall
is_stock "$c" "" 2
no_prev "$c"
c="uninstall after an update of the stock Tailscale"
install
is_stock "$c" .prev 2
stock 3
uninstall
is_stock "$c" "" 3
no_prev "$c"
c="reinstall with no tailscale-ws-overlay.txt (an overlay before T-039)"
install
rm "$m"
install
is_overlay "$c"
is_stock "$c" .prev 3
echo "check: installer: 8 cases under wine pass"
