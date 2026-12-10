# shellcheck shell=sh
# shellcheck disable=SC2154 # build.sh and pkglib.sh set the variables.
# The Windows pseudo-host windows-amd64 of tailscale-ws (T-033). build.sh
# sources this file after the tests of the patches, in $tree, with the Go
# toolchain, ldflags, VERSION_LONG and the function linked_go.
#
# Out (/out/dist):
#   tailscale-ws-RELEASE-windows-amd64.zip  tailscaled.exe, tailscale.exe,
#       wintun.dll, LICENSE (Tailscale), wintun-LICENSE.txt
#   tailscale-ws-RELEASE-windows-amd64-setup.exe  the overlay installer
#       (installer.nsi)
#   tailscale-ws-RELEASE-windows-amd64.linked.txt  each input of the links
#   tailscale-ws-RELEASE-windows-amd64.components.txt  each package of Alpine
# There is no archive .tar.gz and no bare asset. scripts/check-pe.py
# checks each PE file (the owner, 2026-12-10: it replaces check-static.sh).
w=/work/win
t=tailscale-ws-$PKG_RELEASE-windows-amd64
mkdir -p "$w/stage" /work/wintest

# The test binaries of the patched packages for Windows: they must
# compile (the tests run on Linux, in build.sh).
# shellcheck disable=SC2046 # one word for each package.
GOOS=windows GOARCH=amd64 go test -c -tags ts_debug_websockets -o /work/wintest/ $(cat /work/testpkgs.txt) ||
    die "a test of the patches does not compile for Windows"
say "the tests of the patches compile for windows/amd64"

# The programs: the same tree, tags and -X stamps as on Linux. derper is
# not a program of Windows here.
GOOS=windows GOARCH=amd64 go build -trimpath -buildvcs=false -tags ts_debug_websockets -ldflags="$ldflags" \
    -o "$w/stage/" ./cmd/tailscaled ./cmd/tailscale
for f in tailscaled.exe tailscale.exe; do
    m=$(go version -m "$w/stage/$f")
    for want in "build	GOOS=windows" "build	GOARCH=amd64" "build	CGO_ENABLED=0" "build	-trimpath=true"; do
        echo "$m" | grep -qF -- "$want" || die "$f: go version -m has no '$want'"
    done
    # With -trimpath, go version -m gives no -ldflags: the -X stamps are
    # strings of the file.
    for want in "$VERSION_LONG" "$queue" "$VERSION_GIT_HASH"; do
        grep -qaF "$want" "$w/stage/$f" || die "$f has no string $want (-X stamp)"
    done
done
python3 -I /scripts/check-pe.py "$w/stage/tailscaled.exe" "$w/stage/tailscale.exe" || die "a PE check fails"
say "tailscaled.exe, tailscale.exe: windows/amd64, $VERSION_LONG"

# wintun.dll: the file bin/amd64/wintun.dll of the pinned zip, unmodified.
mkdir /work/wintun
unzip -q "/out/source/$(dep_get wintun asset)" -d /work/wintun
cp /work/wintun/wintun/bin/amd64/wintun.dll "$w/stage/wintun.dll"
cp /work/wintun/wintun/LICENSE.txt "$w/stage/wintun-LICENSE.txt"
cp "$tree/LICENSE" "$w/stage/LICENSE"
cmp /work/wintun/wintun/bin/amd64/wintun.dll "$w/stage/wintun.dll" || die "wintun.dll is not the file of the zip"

# NSIS from its source: makensis (native, with GNU libiconv: the iconv of
# musl refuses CP1252//TRANSLIT and makensis stops with
# "NSISRT_Initialize failed!"), the stubs and the plug-ins (i686 MinGW).
# SOURCE_DATE_EPOCH gives the stubs a fixed PE time stamp. scons -j1:
# the action of the documentation changes the directory, and a parallel
# job then fails. With /cache, the prefix comes from the dep cache.
dep_source nsis
if ! dep_hit nsis dep_nsis_scons; then
    (cd "$dir" && scons -j1 UNICODE=yes XGCC_W32_PREFIX=i686-w64-mingw32- SKIPUTILS=all SKIPDOC=all SKIPMISC=all \
        PREFIX="$deps/nsis" VERSION="$(dep_get nsis version)" APPEND_CPPPATH=/usr/include/gnu-libiconv install) \
        > /work/nsis.log 2>&1 || { tail -n 40 /work/nsis.log >&2; die "the build of NSIS failed"; }
    dep_store nsis
fi
[ "$("$deps/nsis/bin/makensis" -VERSION)" = "v$(dep_get nsis version)" ] || die "makensis is not $(dep_get nsis version)"

# The zip and the installer: each file with the time SOURCE_DATE_EPOCH,
# the names in a fixed order, no extra fields (zip -X), times in UTC.
chmod 0644 "$w/stage"/*
touch -d "@$SOURCE_DATE_EPOCH" "$w/stage"/*
(cd "$w/stage" && TZ=UTC zip -X -D -9 -q "/out/dist/$t.zip" LICENSE tailscale.exe tailscaled.exe wintun-LICENSE.txt wintun.dll)
vi=$PKG_RELEASE
case $vi in *.*.*.*) ;; *) vi=$vi.0 ;; esac
"$deps/nsis/bin/makensis" -V2 -WX -DRELEASE="$PKG_RELEASE" -DVIVERSION="$vi" -DSRC="$w/stage" \
    -DOUTFILE="/out/dist/$t-setup.exe" /recipe/installer.nsi || die "makensis failed"
python3 -I /scripts/check-pe.py --machine i386 "/out/dist/$t-setup.exe" || die "the PE check of the installer fails"
say "$t.zip and $t-setup.exe"

# linked.txt: the Go modules of the two programs, the stub of NSIS in the
# installer, and wintun.dll (not linked: a file beside the programs).
l=/out/dist/$t.linked.txt
linked_go "$l" "$w/stage/tailscaled.exe" "$w/stage/tailscale.exe"
{
    printf '%s\tdep:nsis\t%s\tZlib\t%s\n' "$deps/nsis/share/nsis/Stubs/zlib-x86-unicode" "$(dep_get nsis version)" "$(dep_get nsis asset)"
    printf '%s\tdep:wintun\t%s\tLicenseRef-Wintun-Prebuilt-Binaries\t%s\n' "wintun/bin/amd64/wintun.dll" "$(dep_get wintun version)" "$(dep_get wintun asset)"
} >> "$l"
say "linked.txt: $(grep -vc '^#' "$l") lines"

apk list --installed > /work/apk.list
{
    echo "# The packages of Alpine in the build of $PKG_NAME $PKG_RELEASE on windows-amd64."
    echo "# $PKG_NAME $PKG_SOURCE_REF $PKG_SOURCE_COMMIT. The inputs of the links: $t.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/$t.components.txt"
[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
