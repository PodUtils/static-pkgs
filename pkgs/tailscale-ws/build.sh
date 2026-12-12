#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static tailscale-ws in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source (the same bytes on each host): the tarball of the tag,
# the patches of patches/, tailscale-ws-VERSION-vendor.tar.xz (go mod
# vendor), go1.27.4.src.tar.gz and its signature. /out/dist:
#   tailscale-ws-RELEASE-linux-ARCH.tar.gz   ./bin/tailscaled, ./bin/tailscale, ./bin/derper
#   tailscale-ws-RELEASE-linux-ARCH.linked.txt  each Go module of the links
#   tailscale-ws-RELEASE-linux-ARCH.components.txt  each package of Alpine
# For the Windows pseudo-host windows-amd64, windows.sh writes the assets
# tailscale-ws-RELEASE-windows-amd64.* and -windows-amd64-setup.exe.
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# The licence of the vendored Go module in the directory DIR: the
# words of its LICENSE (or COPYING) file; unknown when none is known.
licence_of() {
    o_f=$(find "$1" -maxdepth 1 -type f \( -name 'LICENSE*' -o -name 'LICENCE*' -o -name 'COPYING*' \) | sort | head -n1)
    if [ -z "$o_f" ]; then
        echo unknown
    elif grep -q 'Mozilla Public License' "$o_f"; then
        echo MPL-2.0
    elif grep -q 'Apache License' "$o_f"; then
        echo Apache-2.0
    elif grep -q 'Permission is hereby granted, free of charge' "$o_f"; then
        echo MIT
    elif grep -q 'Permission to use, copy, modify, and\(/or\)\{0,1\} distribute' "$o_f"; then
        echo ISC
    elif grep -q 'The FreeType License' "$o_f" && grep -q 'GNU General Public License (GPL), version 2 or later' "$o_f"; then
        echo 'FTL OR GPL-2.0-or-later'
    elif grep -q 'Redistributions in binary form' "$o_f"; then
        if grep -qi 'Neither the name\|endorse or promote' "$o_f"; then echo BSD-3-Clause; else echo BSD-2-Clause; fi
    else
        echo unknown
    fi
}

# make.bash of Go needs bash. windows-amd64: zip, and the tools that
# build NSIS (windows.sh).
case $PKG_ARCH in
    windows-amd64) start go bash zip scons i686-mingw-w64-gcc g++ zlib-dev gnu-libiconv-dev ;;
    *) start go bash ;;
esac
pkg_source
# wintun.dll (windows-amd64) and NSIS (the installer of windows-amd64):
# their source assets are the same on each host.
dep_fetch wintun
dep_fetch nsis
# Each patch must apply: apply_patches stops the build at the first
# patch that does not apply (git apply, no fuzz).
apply_patches

# The Go toolchain: Go 1.27.4 from its signed source, with the Go of
# Alpine (1.26) as the bootstrap toolchain. make.bash builds Go in its
# directory, thus the build copies the source to /work/deps/go first.
# With /cache, the toolchain comes from the dep cache.
boot=$(go env GOROOT)
dep_source go
if ! dep_hit go dep_go_toolchain; then
    cp -a "$dir" "$deps/go"
    (cd "$deps/go/src" && env -u GOROOT -u GOOS -u GOARCH GOROOT_BOOTSTRAP="$boot" GOTOOLCHAIN=local CGO_ENABLED=0 ./make.bash)
    dep_store go
fi
export PATH="$deps/go/bin:$PATH"
gover=$(go env GOVERSION)
[ "$gover" = "go$(dep_get go version)" ] || die "the toolchain is $gover, not go$(dep_get go version)"
say "the Go toolchain is $gover ($(command -v go))"

# GOARCH of the host. A host of build.cross (PKG_CROSS=1) builds with the
# Go cross compiler in the container of amd64: the tests of the patches
# run there for amd64 and compile for the host (go test -c), and
# qemu-user (binfmt_misc of scripts/binfmt.sh) runs the programs of the
# host. armv6: the CPU arm1176 of qemu-user (ARMv6, VFPv2, no NEON), as
# in check.sh. i686 builds in its own container (linux/386).
garm=
[ "$PKG_ARCH" != armv6 ] || export QEMU_CPU=arm1176
case $PKG_ARCH in
    amd64 | arm64 | riscv64 | ppc64le | s390x) garch=$PKG_ARCH ;;
    windows-amd64) garch=amd64 ;;
    i686) garch=386 ;;
    armv7) garch=arm garm=7 ;;
    armv6) garch=arm garm=6 ;;
    loongarch64) garch=loong64 ;;
    *) die "no GOARCH for $PKG_ARCH" ;;
esac
# Go writes its caches into /work (or the cache of scripts/prelude.sh). It
# fetches no toolchain (local). The modules come from the Go module proxy;
# the go command checks each one against go.sum (and the checksum
# database for go.sum).
export GOPATH=/work/gopath GOTOOLCHAIN=local CGO_ENABLED=0 GOFLAGS=-mod=mod
GOCACHE=${GOCACHE:-/work/gocache}
export GOCACHE
cd "$tree"
grep -qx "go $(dep_get go version)" go.mod || die "go.mod does not ask for go $(dep_get go version)"

# vendor/: the source of each module of the build (go mod vendor), after
# the patches. go mod verify checks the modules of the cache against
# go.sum. The vendor asset is the same on each host. go mod vendor runs
# in a copy of the tree with no package of VENDOR_SKIP, with a copy of
# go.mod with no tool directive (-modfile) and the same go.sum. The tools
# of go.mod (golangci-lint, frizbee) and the gokrazy appliances with their
# kernel and firmware images (gokrazy/tsapp*, gokrazy/natlabapp*, their
# test, tstest/natlab/vmtest) are not in the build: their modules are not
# in vendor/ (2026-12-10: 59.8 MB with them, 14.3 MB without). The build
# reads the go.mod of upstream, with -mod=vendor and GOPROXY=off: a module
# of the links that vendor/ does not hold stops the build, and linked_go
# checks each module of go version -m against vendor/modules.txt.
VENDOR_SKIP="gokrazy/tsapp gokrazy/tsapp-pi.arm64 gokrazy/tsapp-vm.arm64 gokrazy/natlabapp gokrazy/natlabapp.arm64 gokrazy/gokrazy_test.go tstest/natlab/vmtest"
cp -a "$tree" /work/vtree
for f in $VENDOR_SKIP; do
    [ -e "/work/vtree/$f" ] || die "VENDOR_SKIP: $f is not in the tree"
    rm -r "/work/vtree/$f"
done
for f in /work/vtree/gokrazy/tsapp* /work/vtree/gokrazy/natlabapp*; do
    [ ! -e "$f" ] || die "VENDOR_SKIP does not give ${f#/work/vtree/}"
done
sed '/^tool (/,/^)/d; /^tool[[:space:]]/d' go.mod > /work/vendor.mod
cp go.sum /work/vendor.sum
if diff go.mod /work/vendor.mod | grep -q '^>'; then die "vendor.mod adds a line to go.mod"; fi
if go mod edit -json /work/vendor.mod | grep -q '"Tool"'; then die "vendor.mod has a tool directive"; fi
(cd /work/vtree && retry go mod vendor -modfile=/work/vendor.mod && go mod verify -modfile=/work/vendor.mod) ||
    die "go mod vendor failed"
cmp go.sum /work/vendor.sum || die "go mod vendor changed go.sum"
[ ! -e vendor ] || die "the tree has a directory vendor/"
mv /work/vtree/vendor vendor
rm -rf /work/vtree
vendor=tailscale-ws-$PKG_VERSION-vendor.tar.xz
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$tree" -cf - vendor | xz -T1 -9 > "/out/source/$vendor"
say "$vendor: $(grep -c '^# ' vendor/modules.txt) modules"
export GOFLAGS=-mod=vendor GOPROXY=off

# The version of upstream (build_dist.sh: go run ./cmd/mkversion, then
# -X tailscale.com/version...). The short version is the version of
# upstream. The long version adds the commit of upstream (-t) and the
# patch queue (-g): its ID is the git tree ID of the directory patches/
# (git rev-parse HEAD:pkgs/tailscale-ws/patches in static-pkgs).
mkdir /work/queue
for f in $(echo "$PKG_PATCHES" | tr , ' '); do cp "/recipe/$f" /work/queue/; done
[ "$(cd /recipe/patches && find . -type f | sort)" = "$(cd /work/queue && find . -type f | sort)" ] ||
    die "patches/ has files that pkg.toml does not give"
git -C /work/queue init -q
git -C /work/queue add .
queue=$(git -C /work/queue write-tree)
c9=$(echo "$PKG_SOURCE_COMMIT" | cut -c1-9)
q9=$(echo "$queue" | cut -c1-9)
mkv=$(TS_VERSION_LONG="$PKG_VERSION-t$c9-g$q9" TS_VERSION_GIT_HASH=$PKG_SOURCE_COMMIT \
    TS_VERSION_EXTRA_GIT_HASH=$queue TS_VERSION_GIT_DATE=$SOURCE_DATE_EPOCH go run ./cmd/mkversion) ||
    die "cmd/mkversion failed"
eval "$mkv"
[ "$VERSION_SHORT" = "$PKG_VERSION" ] || die "mkversion gives the short version $VERSION_SHORT"
say "version $VERSION_SHORT, long $VERSION_LONG, patch queue $queue"
ldflags="-s -w -buildid= -X tailscale.com/version.longStamp=$VERSION_LONG"
ldflags="$ldflags -X tailscale.com/version.shortStamp=$VERSION_SHORT"
ldflags="$ldflags -X tailscale.com/version.gitCommitStamp=$VERSION_GIT_HASH"
ldflags="$ldflags -X tailscale.com/version.extraGitCommitStamp=$VERSION_EXTRA_HASH"

# The test of each patch (TestRelayPatch*) in the packages that the
# patches change, for the GOARCH of the host (amd64 for a host of
# build.cross). Each patch Pn has a test.
grep -h '^+++ b/' /recipe/patches/*.patch | sed 's|^+++ b/||; s|/[^/]*$||' | sort -u | sed 's|^|./|' > /work/testpkgs.txt
tarch=$garch tarm=$garm
[ -z "${PKG_CROSS:-}" ] || tarch=amd64 tarm=
# shellcheck disable=SC2046 # one word for each package.
TS_DISABLE_FEATURE=captiveportal,portmapper TS_PANIC_IF_HIT_MAIN_CONTROL=1 GOARCH=$tarch GOARM=$tarm GOFLAGS="$GOFLAGS -tags=ts_debug_websockets" go test -count=1 -run '^TestRelayPatch' -v \
    $(cat /work/testpkgs.txt) > /work/test.log 2>&1 || {
    awk -f /recipe/test-failures.awk /work/test.log >&2
    die "a test of the patches fails"
}
grep -E '^(--- |ok |FAIL|PASS)' /work/test.log
# A patch can have several parts. Require a passing test per logical
# patch, also after removing an obsolete patch from the middle.
python3 -I /scripts/tailscale-ws-patches.py --pkg-toml /recipe/pkg.toml ids > /work/patch-ids
[ -s /work/patch-ids ] || die "empty patch queue"
while read -r i; do
    grep -q "^--- PASS: TestRelayPatchP${i}[^0-9]" /work/test.log || die "no passing test of the patch P$i"
done < /work/patch-ids
say "the tests of $(wc -l < /work/patch-ids) patches pass ($tarch)"
if [ "${TS_CHECK_FIXTURES:-0}" = 1 ]; then
    # Only the native checks mount /fixtures. No test binary enters a release.
    go test -c -tags ts_debug_websockets -o /fixtures/ ./cmd/tailscaled ./ssh/tailssh
    go build -o /fixtures/restrict /recipe/restrict.go
    go build -o /fixtures/check-profile /recipe/testprofile/main.go
fi
if [ -n "${PKG_CROSS:-}" ]; then
    mkdir /work/crosstest
    # shellcheck disable=SC2046 # one word for each package.
    GOARCH=$garch GOARM=$garm go test -c -tags ts_debug_websockets -o /work/crosstest/ $(cat /work/testpkgs.txt) ||
        die "a test of the patches does not compile for $garch"
    say "the tests of the patches compile for linux/$garch"
fi

# Each Go module of the links of the files FILE... (go version -m) into
# the file OUT: owner tailscale-ws (the main module, in the tarball of the
# tag; each other module, in the vendor asset), dep:go (the standard
# library and the runtime).
linked_go() {
    l_out=$1
    shift
    go version -m "$@" | awk -F '\t' '$2 == "mod" || $2 == "dep" { print $2, $3, $4 }' | sort -u > /work/modules.txt
    l_asset=$(basename "$PKG_SOURCE_TARBALL")
    {
        echo "# The Go modules of the static links of $(for l_f; do basename "$l_f"; done | tr '\n' ' ')(go version -m)."
        echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
        while read -r kind mod ver; do
            if [ "$kind" = mod ]; then
                [ "$mod" = tailscale.com ] || die "the main module is $mod"
                printf '%s@%s\ttailscale-ws\t%s\tBSD-3-Clause\t%s\n' "$mod" "$PKG_SOURCE_REF" "$PKG_SOURCE_REF" "$l_asset"
                continue
            fi
            grep -qx "# $mod $ver" "$tree/vendor/modules.txt" || die "$mod $ver is not in vendor/modules.txt"
            printf '%s@%s\ttailscale-ws\t%s\t%s\t%s\n' "$mod" "$ver" "$ver" "$(licence_of "$tree/vendor/$mod")" "$vendor"
        done < /work/modules.txt
        printf '%s\tdep:go\t%s\tBSD-3-Clause\t%s\n' "$deps/go/src" "$(dep_get go version)" "$(dep_get go asset)"
    } > "$l_out"
    grep -q '^github.com/coder/websocket@' "$l_out" || die "linked.txt has no module coder/websocket (P1)"
}

if [ "$PKG_ARCH" = windows-amd64 ]; then
    # shellcheck source=/dev/null # windows.sh of the recipe, at /recipe.
    . /recipe/windows.sh
    exit 0
fi

# The binaries: Go with no cgo (static), the tag ts_debug_websockets (P1).
GOARCH=$garch GOARM=$garm go build -trimpath -buildvcs=false -tags ts_debug_websockets -ldflags="$ldflags" \
    -o /work/stage/bin/ ./cmd/tailscaled ./cmd/tailscale ./cmd/derper
cd /
b=/work/stage/bin
if [ "${TS_CHECK_FIXTURES:-0}" = 1 ]; then
    mkdir -p /fixtures/bin
    cp "$b/tailscaled" /fixtures/bin/
fi
for f in tailscaled tailscale derper; do
    file "$b/$f"
    go version -m "$b/$f" | grep -qx "	build	GOARCH=$garch" || die "$f is not for GOARCH $garch"
    [ -z "$garm" ] || go version -m "$b/$f" | grep -qx "	build	GOARM=$garm" || die "$f is not for GOARM $garm"
    readelf -lW "$b/$f" | grep -q 'Requesting program interpreter' && die "$f asks for a program interpreter"
    readelf -dW "$b/$f" | grep -q '(NEEDED)' && die "$f has a NEEDED entry"
done
for f in tailscaled tailscale; do
    line=$("$b/$f" --version | head -n1)
    [ "$line" = "$PKG_VERSION" ] || die "$f --version gives '$line'"
    "$b/$f" --version | grep -qx "  long version: $VERSION_LONG" || die "$f --version has no long version $VERSION_LONG"
    "$b/$f" --version | grep -qx "  other commit: $queue" || die "$f --version has no patch queue $queue"
done
line=$("$b/derper" --version)
[ "$line" = "$VERSION_LONG" ] || die "derper --version gives '$line'"
say "--version: $PKG_VERSION, $VERSION_LONG"
pack tailscale-ws /work/stage

l=/out/dist/tailscale-ws-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt
linked_go "$l" $b/tailscaled $b/tailscale $b/derper
say "linked.txt: $(grep -vc '^#' "$l") modules"
apk list --installed > /work/apk.list
finish
