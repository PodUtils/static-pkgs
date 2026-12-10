#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static rungvx of gvx with the five patches of pkg.toml in the
# pinned Alpine container (scripts/build.sh starts it). scripts/pkglib.sh
# has the common functions.
#
# Out: /out/source: the tarball of the tag, the five patches,
#   gvx-VERSION-vendor.tar.xz (the Go modules: go mod vendor) and
#   go1.27.4.src.tar.gz (the Go toolchain).
# /out/dist:
#   gvx-RELEASE-linux-ARCH.tar.gz    ./bin/rungvx
#   gvx-RELEASE-linux-ARCH.linked.txt  each Go module of the link
#   gvx-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# The Go of Alpine (1.26) is the bootstrap of Go 1.27.4; make.bash needs bash.
# tag_check needs ssh-keygen for the SSH signature of the tag (keys/allowed_signers).
start go bash openssh-keygen
pkg_source

# Go 1.27.4 from its pinned source ([[dep]] go), in /work/deps/go (the dep
# cache keeps it). make.bash writes the path of GOROOT into the toolchain:
# the build is in place, so a prefix from the cache has the same path.
dep_source go
if ! dep_hit go gvx_go "$(go env GOVERSION)"; then
    mv "$dir" "$deps/go"
    (cd "$deps/go/src" && env -u GOFLAGS GOROOT_BOOTSTRAP="$(go env GOROOT)" GOTOOLCHAIN=local ./make.bash)
    rm -rf "$deps/go/pkg/obj"
    dep_store go
fi
PATH=$deps/go/bin:$PATH
export PATH
gover=$(go env GOVERSION)
[ "$gover" = "go$(dep_get go version)" ] || die "the toolchain is $gover, not go$(dep_get go version)"
say "the toolchain: $gover ($(command -v go))"

# A git tree of the commit: the files of the tarball (pkg_source checked
# that they are the files of the commit) with the .git of the tag. Then
# go build records the tag and the commit (vcs.revision), and the patches
# make the version TAG+dirty (vcs.modified).
git_fetch "$PKG_SOURCE_REPO" "$PKG_SOURCE_REF"
tag_check "$PKG_SOURCE_REF" "$PKG_SOURCE_COMMIT" ""
mv /work/git/.git "$tree/.git"
rm -rf /work/git
git -C "$tree" reset -q "$PKG_SOURCE_COMMIT"
st=$(git -C "$tree" status --porcelain --ignored)
[ -z "$st" ] || die "the tree of the tarball is not the commit $PKG_SOURCE_COMMIT: $st"
say "the tree is a clean checkout of $PKG_SOURCE_REF ($PKG_SOURCE_COMMIT)"
apply_patches

# The Go modules: go mod download checks each module against go.sum (and
# the checksum database), go mod verify checks the module cache again, and
# go mod vendor writes vendor/ for the build and for the source asset.
# Then the build is offline (GOPROXY=off, -mod=vendor) with no cgo.
export GOPATH=/work/gopath GOTOOLCHAIN=local CGO_ENABLED=0 GOENV=off GOWORK=off GOFLAGS='' GOTELEMETRY=off
GOCACHE=${GOCACHE:-/work/gocache}
export GOCACHE
cd "$tree"
retry env GOPROXY=https://proxy.golang.org GOSUMDB=sum.golang.org go mod download
go mod verify
GOPROXY=off go mod vendor
top=$(basename "$tree")
vend=$PKG_NAME-$PKG_VERSION-vendor.tar.xz
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$src" -cf - "$top/vendor" | xz -T1 -9 > "/out/source/$vend"
say "$vend: $(grep -c '^# ' vendor/modules.txt) modules (go mod vendor)"
GOPROXY=off go build -mod=vendor -trimpath -buildvcs=true -ldflags='-s -w -buildid=' \
    -o /work/stage/bin/rungvx ./cmd/rungvx
cd /
stage_check
b=/work/stage/bin
$b/rungvx version > /work/version.txt
cat /work/version.txt
line=$(head -n1 /work/version.txt)
[ "$line" = "rungvx v$PKG_VERSION+dirty" ] || die "rungvx version gives '$line'"
grep -qx "commit $PKG_SOURCE_COMMIT (.*) modified" /work/version.txt || die "rungvx version gives no commit $PKG_SOURCE_COMMIT"
grep -q "^go $gover linux/" /work/version.txt || die "rungvx version gives no $gover"
grep -qx 'build options: cgo=0 tags=none extensions=none' /work/version.txt || die "rungvx version gives other build options"
$b/rungvx run -h 2>&1 | grep -q -- '-link-socket' || die "rungvx run has no --link-socket (patch 478)"
pack gvx /work/stage

# Each Go module of the link (go version -m): owner gvx (the main module,
# and each module of vendor/ in the vendor asset), dep:go (the standard
# library and the runtime of the toolchain).
apk list --installed > /work/apk.list
go version -m $b/rungvx > /work/modules.txt
asset=$(basename "$PKG_SOURCE_TARBALL")
l=/out/dist/gvx-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt
{
    echo "# The Go modules of the static link of rungvx (go version -m)."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    awk -F '\t' '$2 == "mod" || $2 == "dep" { print $2, $3, $4 }' /work/modules.txt | while read -r kind mod ver; do
        if [ "$kind" = dep ]; then
            grep -qx "# $mod $ver" "$tree/vendor/modules.txt" || die "$mod $ver is not in vendor/modules.txt"
            printf '%s@%s\tgvx\t%s\t-\t%s\n' "$mod" "$ver" "$ver" "$vend"
        else
            printf '%s@%s\tgvx\t%s\t-\t%s\n' "$mod" "$PKG_SOURCE_REF" "$PKG_SOURCE_REF" "$asset"
        fi
    done
    printf '%s\tdep:go\t%s\t-\t%s\n' "$deps/go/src" "$(dep_get go version)" "$(dep_get go asset)"
} > "$l"
grep -q '^golang.org/x/sys@' "$l" || die "linked.txt has no module golang.org/x/sys"
say "linked.txt: $(grep -vc '^#' "$l") modules"
finish
