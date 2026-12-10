#!/bin/sh
# Check the assets of the Windows pseudo-host windows-amd64 of
# tailscale-ws (T-033). check.sh runs this file for windows-amd64.
#
#   sh pkgs/tailscale-ws/check-windows.sh DIST RELEASE windows-amd64
#
# scripts/check-pe.py replaces check-static.sh of podcrates (the owner,
# 2026-12-10): AMD64, only system DLLs in the import table, no import of
# wintun.dll, no certificate table. The zip holds the expected members;
# wintun.dll is the unmodified file of the source asset; each program has
# the long version with the patch queue. The installer is a PE file of
# i386 (the stub of NSIS) with no certificate table. With wine on this
# host, tailscale.exe --version must give the version; with no wine, the
# check tells so and skips the step.
set -eu
die() { echo "check: $*" >&2; exit 1; }
[ "$#" -eq 3 ] || { echo "usage: check-windows.sh DIST RELEASE windows-amd64" >&2; exit 2; }
dist=$1 release=$2 arch=$3
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
pkg() { python3 -I "$root/scripts/pkg.py" "$@"; }
version=$(pkg get "$here" version)
t=tailscale-ws-$release-$arch
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for f in "$t.zip" "$t-setup.exe" "$t.linked.txt" "$t.components.txt"; do
    [ -f "$dist/$f" ] || die "no asset $dist/$f"
done

python3 -I -m zipfile -l "$dist/$t.zip" | awk 'NR > 1 { print $1 }' | sort > "$work/members.got"
printf '%s\n' LICENSE tailscale.exe tailscaled.exe wintun-LICENSE.txt wintun.dll > "$work/members.want"
diff -u "$work/members.want" "$work/members.got" || die "the members of $t.zip are not the expected members (above)"
mkdir "$work/x"
python3 -I -m zipfile -e "$dist/$t.zip" "$work/x"
echo "check: $(wc -l < "$work/members.got") members of $t.zip"

python3 -I "$root/scripts/check-pe.py" "$work/x/tailscaled.exe" "$work/x/tailscale.exe" || die "a PE check of $t.zip fails"
python3 -I "$root/scripts/check-pe.py" --machine i386 "$dist/$t-setup.exe" || die "the PE check of $t-setup.exe fails"
echo "check: tailscaled.exe and tailscale.exe: AMD64, system DLLs only, no certificate table"

# wintun.dll: bin/amd64/wintun.dll of the source asset, unmodified.
asset=$(pkg sources "$here" | awk -F '\t' '$1 == "wintun" { print $2 }')
python3 -I -m zipfile -e "$dist/../source/$asset" "$work/wintun"
cmp "$work/wintun/wintun/bin/amd64/wintun.dll" "$work/x/wintun.dll" || die "wintun.dll is not bin/amd64/wintun.dll of $asset"
echo "check: wintun.dll is bin/amd64/wintun.dll of $asset"

# The long version (-tCOMMIT-gQUEUE) is in each program (-X stamp).
for f in tailscaled.exe tailscale.exe; do
    long=$(grep -aoE "$version-t[0-9a-f]{9}-g[0-9a-f]{9}" "$work/x/$f" | head -n1) || true
    [ -n "$long" ] || die "$f has no long version $version-tCOMMIT-gQUEUE"
    echo "check: $f: long version $long"
done

if command -v wine > /dev/null 2>&1; then
    line=$(WINEDEBUG=-all wine "$work/x/tailscale.exe" --version 2>&1 | head -n1 | tr -d '\r') || true
    [ "$line" = "$version" ] || die "wine tailscale.exe --version gives '$line', not '$version'"
    echo "check: wine tailscale.exe --version: $line"
else
    echo "check: no wine command on this host: skip tailscale.exe --version (the image of build.image has no wine)"
fi

python3 -I "$root/scripts/pkg.py" linked "$here" "$dist/$t.linked.txt" "$dist/../source"
echo "check: tailscale-ws $release $arch: the assets pass"
