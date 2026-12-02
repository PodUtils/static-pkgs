#!/bin/sh
# Build the static age and age-keygen in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), the PKG_* values of
# scripts/pkg.py env, PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   age-vVERSION-source.tar.gz          the source tarball of upstream, with
#                                       the vendored Go modules
#   age-vVERSION-source.tar.gz.proof    its Sigsum proof
# and /out/dist:
#   age-RELEASE-linux-ARCH.tar.gz       ./bin/age, ./bin/age-keygen
#   age-RELEASE-linux-ARCH.linked.txt   each Go module of the link
#   age-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "age: $*"; }
die() { echo "age: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

# One value of [source] of pkg.toml that scripts/pkg.py env does not give.
source_get() {
    python3 -I -c 'import sys, tomllib; print(tomllib.load(open(sys.argv[1], "rb"))["source"][sys.argv[2]])' \
        /recipe/pkg.toml "$1"
}

# The licence of the Go module in the directory DIR, from its LICENSE.
licence_of() {
    f=$1/LICENSE
    [ -f "$f" ] || die "no LICENSE in $1"
    if grep -q 'Permission is hereby granted, free of charge' "$f"; then
        echo MIT
    elif grep -q 'Redistributions in binary form' "$f" && grep -q 'Neither the name' "$f"; then
        echo BSD-3-Clause
    elif grep -q 'Apache License' "$f"; then
        echo Apache-2.0
    else
        die "no known licence in $f"
    fi
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
case $(uname -m) in
    x86_64) arch=amd64 ;;
    aarch64) arch=arm64 ;;
    *) die "no host $(uname -m)" ;;
esac
[ "$arch" = "$PKG_ARCH" ] || die "the container runs on $arch, not on $PKG_ARCH"

retry apk update
retry apk upgrade
# The Go toolchain of Alpine, and the tools of this script.
retry apk add go python3 binutils curl diffutils file git gzip tar

# Go writes its caches into /work; it fetches no toolchain (local) and
# uses the vendored modules of the source.
export GOPATH=/work/gopath GOCACHE=/work/gocache GOTOOLCHAIN=local CGO_ENABLED=0
src=/work/src
name=$(basename "$PKG_SOURCE_TARBALL")
tree=$src/age
mkdir -p "$src" /work/tools /out/dist /out/source

# The SHA-256 of the tarball and its Sigsum proof: sigsum-verify of
# sigsum-go (go install checks the module with go.sum of the checksum
# database), the keys of upstream in keys/ and the policy of upstream.
proof=$(source_get proof)
pname=$(basename "$proof")
retry curl -qfsSL --max-time 900 -o "/out/source/$name" "$PKG_SOURCE_TARBALL"
retry curl -qfsSL --max-time 60 -o "/out/source/$pname" "$proof"
(cd /out/source && echo "$PKG_SOURCE_TARBALL_SHA256  $name" | sha256sum -c - > /dev/null) ||
    die "$name has another SHA-256 than $PKG_SOURCE_TARBALL_SHA256"
retry env GOBIN=/work/tools GOFLAGS=-mod=mod go install "$(source_get proof-verifier)"
/work/tools/sigsum-verify -k "/recipe/$(source_get proof-keys)" -P "$(source_get proof-policy)" \
    "/out/source/$pname" < "/out/source/$name" || die "the Sigsum proof of $name does not verify"
say "$name: SHA-256 and the Sigsum proof pass"
tar -xzf "/out/source/$name" -C "$src"
[ -f "$tree/go.mod" ] || die "$name has no age/go.mod"

# The tag is the commit, and each file of the commit has the same bytes
# in the tarball. The tarball adds vendor/ and the files version.go.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
mkdir -p /work/tree
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
rc=0
diff -rq --no-dereference /work/tree "$tree" > /work/tree.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of the commit and the tarball failed with exit $rc"
if grep -v -e "^Only in $tree" /work/tree.diff; then
    die "the tarball and the commit $PKG_SOURCE_COMMIT differ (above)"
fi
grep "^Only in $tree" /work/tree.diff | grep -v -e "^Only in $tree: vendor\$" \
    -e "^Only in $tree/cmd/[a-z-]*: version.go\$" -e "^Only in $tree/extra/[a-z-]*: version.go\$" &&
    die "the tarball has more files than vendor/ and version.go (above)"
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it in $name has the same bytes"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# vendor/ is the output of go mod vendor: each module has the hash of
# go.sum (the go command checks it at the download).
cd "$tree"
retry env GOFLAGS=-mod=mod go mod vendor -o /work/vendor
diff -r "$tree/vendor" /work/vendor || die "vendor/ of $name is not the output of go mod vendor"
say "vendor/ is the output of go mod vendor for go.sum"

# A static binary of Go (CGO_ENABLED=0): the linker of Go, no libc.
stage=/work/stage
mkdir -p "$stage/bin"
GOFLAGS=-mod=vendor go build -trimpath -buildvcs=false -ldflags='-s -w -buildid=' \
    -o "$stage/bin/" ./cmd/age ./cmd/age-keygen
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
for b in age age-keygen; do
    f=$stage/bin/$b
    chmod 0755 "$f"
    readelf -lW "$f" | grep -q 'Requesting program interpreter' && die "$b asks for a program interpreter"
    readelf -dW "$f" | grep -q '(NEEDED)' && die "$b has a NEEDED entry"
    file "$f"
    [ "$("$f" --version)" = "v$PKG_VERSION" ] || die "$b does not report v$PKG_VERSION"
done
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/age-$suffix.tar.gz"
gzip -t "/out/dist/age-$suffix.tar.gz"

# The linker of Go writes no map. go version -m gives each module of the
# link: owner age (the module of age and its vendored modules, in the
# source tarball), and apk:go (the standard library and the runtime).
apk list --installed > /work/apk.list
goroot=$(go env GOROOT)
gopv=$(apk info -W "$goroot/src/runtime/proc.go" 2> /dev/null | sed -n 's/.* is owned by //p')
[ -n "$gopv" ] || die "no package of $goroot"
golic=$(awk -v p="$gopv " 'index($0, p) == 1' /work/apk.list | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
: > /work/rows.txt
for b in age age-keygen; do
    go version -m "$stage/bin/$b" > /work/modules.txt
    grep -q "^	path	filippo.io/age/cmd/$b\$" /work/modules.txt || die "$b is not filippo.io/age/cmd/$b"
    awk -F '\t' '$2 == "mod" || $2 == "dep" { print $2, $3, $4 }' /work/modules.txt > /work/mods.txt
    while read -r kind mod ver; do
        if [ "$kind" = mod ]; then
            [ "$mod" = filippo.io/age ] || die "the main module of $b is $mod"
            ver=$PKG_SOURCE_REF dir=$tree
        else
            dir=$tree/vendor/$mod
            grep -qx "# $mod $ver" "$tree/vendor/modules.txt" || die "$mod $ver is not in vendor/modules.txt"
        fi
        lic=$(licence_of "$dir")
        printf '%s@%s\tage\t%s\t%s\t%s\n' "$mod" "$ver" "$ver" "$lic" "$name" >> /work/rows.txt
    done < /work/mods.txt
    printf '%s\tapk:go\t%s\t%s\t-\n' "$goroot/src" "${gopv#go-}" "${golic:-unknown}" >> /work/rows.txt
done
{
    echo "# The Go modules of the static link of age and age-keygen (go version -m)."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    sort -u /work/rows.txt
} > "/out/dist/age-$suffix.linked.txt"
grep -q "	age	" "/out/dist/age-$suffix.linked.txt" || die "linked.txt has no module of age"
cat "/out/dist/age-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of age $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# age $PKG_SOURCE_REF $PKG_SOURCE_COMMIT, $(go version | cut -d' ' -f3). The modules of the link: age-$suffix.linked.txt."
    echo "# The build tool $(source_get proof-verifier) checks the Sigsum proof; it is not in the link."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/age-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
