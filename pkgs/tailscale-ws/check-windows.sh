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
# i386 (the stub of NSIS) with no certificate table. tailscale.exe and
# tailscaled.exe --version run under wine (T-036): the wine of this host,
# else the wine of Alpine in a container of build.image (apk add wine;
# the programs run with no network). Each must give the short version of
# pkg.toml, the commit of source.commit and the long version. The same
# wine runs check-installer.sh (T-039): the installer and the uninstaller
# with a fake stock Tailscale in a new wine prefix. Only with
# no wine command and no docker command, the check tells so and skips
# the step. STATIC_PKGS_DOCKER_ARGS: more words for the docker run of apk
# add (scripts/build.sh), for example the CA of a local proxy.
set -eu
die() { echo "check: $*" >&2; exit 1; }
[ "$#" -eq 3 ] || { echo "usage: check-windows.sh DIST RELEASE windows-amd64" >&2; exit 2; }
[ -d "$1" ] || die "no directory $1"
dist=$(cd "$1" && pwd) release=$2 arch=$3
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
pkg() { python3 -I "$root/scripts/pkg.py" "$@"; }
version=$(pkg get "$here" version)
t=tailscale-ws-$release-$arch
work=$(mktemp -d)
wimg=static-pkgs-check-wine-$$
trap 'rm -rf "$work"; docker rm -f "$wimg" > /dev/null 2>&1; docker rmi -f "$wimg" > /dev/null 2>&1; true' EXIT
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

# wine_run FILE: FILE --version under wine (stdout).
if command -v wine > /dev/null 2>&1; then
    wine_run() { WINEDEBUG=-all wine "$work/x/$1" --version 2> "$work/wine.err"; }
    wine_v="$(wine --version 2>&1 || true) of this host"
    installer_run() { WINEPREFIX="$work/prefix" sh "$here/check-installer.sh" "$dist/$t-setup.exe" "$work/x"; }
elif command -v docker > /dev/null 2>&1; then
    base=$(pkg get "$here" build.image)
    # shellcheck disable=SC2086 # STATIC_PKGS_DOCKER_ARGS is a list of words.
    docker run --name "$wimg" --platform linux/amd64 ${STATIC_PKGS_DOCKER_ARGS:-} "$base" apk add -q wine > "$work/apk.log" 2>&1 ||
        { cat "$work/apk.log" >&2; die "apk add wine fails in $base"; }
    docker commit "$wimg" "$wimg" > /dev/null || die "docker commit of $wimg fails"
    docker rm "$wimg" > /dev/null
    wine_run() {
        docker run --rm --network none --platform linux/amd64 -e WINEDEBUG=-all -v "$work/x:/x:ro" "$wimg" \
            wine "/x/$1" --version 2> "$work/wine.err"
    }
    installer_run() {
        docker run --rm --network none --platform linux/amd64 -e WINEPREFIX=/tmp/prefix -v "$work/x:/x:ro" \
            -v "$dist:/dist:ro" -v "$here:/recipe:ro" "$wimg" sh /recipe/check-installer.sh "/dist/$t-setup.exe" /x
    }
    wine_v="$(docker run --rm --network none "$wimg" wine --version 2>&1) of Alpine in $base"
else
    wine_v=
    echo "check: no wine command and no docker command on this host: skip tailscale.exe and tailscaled.exe --version and the installer"
fi
if [ -n "$wine_v" ]; then
    commit=$(pkg get "$here" source.commit)
    for f in tailscale.exe tailscaled.exe; do
        out=$(wine_run "$f") || { cat "$work/wine.err" >&2; die "wine $f --version fails"; }
        out=$(echo "$out" | tr -d '\r')
        line=$(echo "$out" | head -n1)
        long=$(echo "$out" | sed -n 's/^  long version: //p')
        [ "$line" = "$version" ] || { cat "$work/wine.err" >&2; die "wine $f --version gives '$line', not '$version'"; }
        echo "$out" | grep -qx "  tailscale commit: $commit" || die "wine $f --version has no tailscale commit $commit"
        case $long in "$version-t$(echo "$commit" | cut -c1-9)-g"[0-9a-f]*) ;; *) die "wine $f --version gives the long version '$long'" ;; esac
        q9=${long##*-g}
        echo "$out" | grep -qx "  other commit: ${q9}[0-9a-f]\{31\}" || die "wine $f --version has no patch queue $q9"
        grep -qaF "$long" "$work/x/$f" || die "$f has no string $long"
        echo "check: wine $f --version: $line, long version $long ($wine_v)"
    done
    installer_run || die "the test of $t-setup.exe under wine fails"
fi

python3 -I "$root/scripts/pkg.py" linked "$here" "$dist/$t.linked.txt" "$dist/../source"
echo "check: tailscale-ws $release $arch: the assets pass"
