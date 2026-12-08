#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static gocryptfs in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball src-deps of gocryptfs and its signature.
# /out/dist:
#   gocryptfs-RELEASE-linux-ARCH.tar.gz    ./bin/gocryptfs, ./bin/gocryptfs-xray
#   gocryptfs-RELEASE-linux-ARCH.linked.txt  each Go module of the links
#   gocryptfs-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start go
pkg_source

# gocryptfs: Go with no cgo (a static binary), the vendored modules, the
# AES-GCM of Go (without_openssl: no OpenSSL). The values of build.bash
# of upstream: the version of VERSION, go-fuse "[vendored]", the date of
# SOURCE_DATE_EPOCH. Go writes its caches into /work (or the cache of
# scripts/prelude.sh) and fetches no toolchain.
export GOPATH=/work/gopath GOTOOLCHAIN=local GOFLAGS=-mod=vendor GOPROXY=off CGO_ENABLED=0
GOCACHE=${GOCACHE:-/work/gocache}
export GOCACHE
gitver=$(cat "$tree/VERSION")
[ "$gitver" = "v$PKG_VERSION" ] || die "VERSION gives '$gitver'"
date=$(date -u -d "@$SOURCE_DATE_EPOCH" +%Y-%m-%d)
ldflags="-s -w -buildid= -X main.GitVersion=$gitver -X main.GitVersionFuse=[vendored] -X main.BuildDate=$date"
cd "$tree"
go build -trimpath -buildvcs=false -tags without_openssl -ldflags="$ldflags" -o /work/stage/bin/gocryptfs .
go build -trimpath -buildvcs=false -tags without_openssl -ldflags="$ldflags" -o /work/stage/bin/gocryptfs-xray ./gocryptfs-xray
cd /
stage_check
b=/work/stage/bin
line=$($b/gocryptfs -version)
case $line in "gocryptfs v$PKG_VERSION without_openssl; go-fuse [vendored]; $date "*) ;; *) die "gocryptfs -version gives '$line'" ;; esac
line=$($b/gocryptfs-xray -version)
case $line in "gocryptfs-xray v$PKG_VERSION "*) ;; *) die "gocryptfs-xray -version gives '$line'" ;; esac
# A new encrypted directory (-init; a low scrypt cost for the test).
mkdir /work/cipher
$b/gocryptfs -q -init -scryptn 10 -extpass 'echo test-password' /work/cipher > /dev/null
[ -f /work/cipher/gocryptfs.conf ] || die "gocryptfs -init writes no gocryptfs.conf"
pack gocryptfs /work/stage

# Each Go module of the links (go version -m): owner gocryptfs (the main
# module and vendor/ of the tarball), apk:go (the standard library).
apk list --installed > /work/apk.list
goroot=$(go env GOROOT)
gopv=$(apk info -W "$goroot/src/runtime/proc.go" 2> /dev/null | sed -n 's/.* is owned by //p')
[ -n "$gopv" ] || die "no package of $goroot"
golic=$(awk -v p="$gopv " 'index($0, p) == 1' /work/apk.list | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
go version -m $b/gocryptfs $b/gocryptfs-xray | awk -F '\t' '$2 == "mod" || $2 == "dep" { print $2, $3, $4 }' |
    sort -u > /work/modules.txt
asset=$(basename "$PKG_SOURCE_TARBALL")
l=/out/dist/gocryptfs-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt
{
    echo "# The Go modules of the static links of gocryptfs and gocryptfs-xray (go version -m)."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r kind mod ver; do
        if [ "$kind" = dep ]; then
            grep -qx "# $mod $ver" "$tree/vendor/modules.txt" || die "$mod $ver is not in vendor/modules.txt"
        else
            ver=$PKG_SOURCE_REF
        fi
        printf '%s@%s\tgocryptfs\t%s\t-\t%s\n' "$mod" "$ver" "$ver" "$asset"
    done < /work/modules.txt
    printf '%s\tapk:go\t%s\t%s\t-\n' "$goroot/src" "${gopv#go-}" "${golic:-unknown}"
} > "$l"
grep -q '^github.com/hanwen/go-fuse/v2@' "$l" || die "linked.txt has no module go-fuse"
say "linked.txt: $(grep -vc '^#' "$l") modules"
finish
