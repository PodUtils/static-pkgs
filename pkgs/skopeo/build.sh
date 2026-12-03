#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static skopeo in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: skopeo-VERSION.tar.xz, the git archive of the commit.
# /out/dist:
#   skopeo-RELEASE-linux-ARCH.tar.gz    ./bin/skopeo
#   skopeo-RELEASE-linux-ARCH.linked.txt  each Go module of the link
#   skopeo-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start go
pkg_source

# skopeo: Go with no cgo (a static binary), the vendored modules, the
# OpenPGP of Go (containers_image_openpgp: no gpgme), no btrfs and no
# devicemapper (they need cgo). Go writes its caches into /work (or the
# cache of scripts/prelude.sh) and fetches no toolchain.
export GOPATH=/work/gopath GOTOOLCHAIN=local CGO_ENABLED=0
GOCACHE=${GOCACHE:-/work/gocache}
export GOCACHE
cd "$tree"
GOFLAGS=-mod=vendor go build -trimpath -buildvcs=false \
    -tags 'containers_image_openpgp exclude_graphdriver_btrfs exclude_graphdriver_devicemapper' \
    -ldflags='-s -w -buildid=' -o /work/stage/bin/skopeo ./cmd/skopeo
cd /
stage_check
b=/work/stage/bin
line=$($b/skopeo --version)
[ "$line" = "skopeo version $PKG_VERSION" ] || die "skopeo --version gives '$line'"
$b/skopeo --help | grep -q 'copy' || die "skopeo --help has no copy"
pack skopeo /work/stage

# Each Go module of the link (go version -m): owner skopeo (the main
# module and vendor/ of the git archive), apk:go (the standard library).
apk list --installed > /work/apk.list
goroot=$(go env GOROOT)
gopv=$(apk info -W "$goroot/src/runtime/proc.go" 2> /dev/null | sed -n 's/.* is owned by //p')
[ -n "$gopv" ] || die "no package of $goroot"
golic=$(awk -v p="$gopv " 'index($0, p) == 1' /work/apk.list | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
go version -m $b/skopeo > /work/modules.txt
asset=$PKG_NAME-$PKG_VERSION.tar.xz
{
    echo "# The Go modules of the static link of skopeo (go version -m)."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    awk -F '\t' '$2 == "mod" || $2 == "dep" { print $2, $3, $4 }' /work/modules.txt | while read -r kind mod ver; do
        if [ "$kind" = dep ]; then
            grep -qx "# $mod $ver" "$tree/vendor/modules.txt" || die "$mod $ver is not in vendor/modules.txt"
        else
            ver=$PKG_SOURCE_REF
        fi
        printf '%s@%s\tskopeo\t%s\t-\t%s\n' "$mod" "$ver" "$ver" "$asset"
    done
    printf '%s\tapk:go\t%s\t%s\t-\n' "$goroot/src" "${gopv#go-}" "${golic:-unknown}"
} > "/out/dist/skopeo-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt"
grep -q '	skopeo	' "/out/dist/skopeo-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt" || die "linked.txt has no module"
say "linked.txt: $(grep -vc '^#' "/out/dist/skopeo-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt") modules"
finish
