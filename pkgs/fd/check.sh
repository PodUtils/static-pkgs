#!/bin/sh
# Check the assets of a build of fd on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/fd/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/fd, a static ELF that reports the version of pkg.toml. fd searches
# a temporary tree: it finds the files of the pattern and of an
# extension, and it skips the files of .gitignore and the hidden files.
# fd reports its version in a scratch container (no file but the archive,
# no network). Each file of the static link with a copyleft licence has
# its source asset in DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
work=$(mktemp -d)
image=
cleanup() {
    [ -z "$image" ] || docker rmi -f "$image" > /dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/fd-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/fd" ] || die "$a holds $members, not ./bin/fd"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
fd=$work/root/bin/fd
sh "$CHECK_STATIC" "$fd"
line=$("$fd" --version)
[ "$line" = "fd $version" ] || die "fd reports '$line', not fd $version"
echo "check: fd: $line"

# A search in a temporary tree (a git repository, so that fd reads
# .gitignore). fd gets no stdin.
t=$work/tree
mkdir -p "$t/.git" "$t/src/deep" "$t/build"
printf 'build/\n' > "$t/.gitignore"
: > "$t/src/needle-a.txt"
: > "$t/src/deep/needle_b.rs"
: > "$t/build/needle-c.txt"
: > "$t/.needle-hidden"
got=$(cd "$t" && "$fd" --color never needle < /dev/null | sort | tr '\n' ' ')
[ "$got" = "src/deep/needle_b.rs src/needle-a.txt " ] || die "fd needle finds '$got'"
got=$(cd "$t" && "$fd" --color never -HI needle < /dev/null | sort | tr '\n' ' ')
[ "$got" = ".needle-hidden build/needle-c.txt src/deep/needle_b.rs src/needle-a.txt " ] ||
    die "fd -HI needle finds '$got'"
got=$(cd "$t" && "$fd" --color never -e rs < /dev/null)
[ "$got" = "src/deep/needle_b.rs" ] || die "fd -e rs finds '$got'"
got=$(cd "$t" && "$fd" --color never -t d deep < /dev/null)
[ "$got" = "src/deep/" ] || [ "$got" = "src/deep" ] || die "fd -t d deep finds '$got'"
echo "check: fd searches a tree, and skips .gitignore and hidden files"

# The binary in a scratch image: no libc, no file of the host.
if command -v docker > /dev/null 2>&1; then
    image=static-pkgs-check-fd:$$
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/fd --version)
    [ "$line" = "fd $version" ] || die "fd reports '$line' in a scratch container"
    echo "check: fd in a scratch container: $line"
else
    echo "check: no docker: the test in a scratch container does not run"
fi

python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/fd-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: fd $release linux-$arch: the assets pass"
