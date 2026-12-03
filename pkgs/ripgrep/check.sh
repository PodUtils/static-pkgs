#!/bin/sh
# Check the assets of a build of ripgrep on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/ripgrep/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/rg, a static ELF that reports the version of pkg.toml. rg searches
# a temporary tree: it finds the lines of the pattern, and it skips the
# files of .gitignore and the hidden files. rg reports its version in a
# scratch container (no file but the archive, no network). Each file of
# the static link with a copyleft licence has its source asset in
# DIST/../source (scripts/pkg.py linked).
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

a=$dist/ripgrep-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/rg" ] || die "$a holds $members, not ./bin/rg"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
rg=$work/root/bin/rg
sh "$CHECK_STATIC" "$rg"
line=$("$rg" --version | head -1)
case $line in "ripgrep $version" | "ripgrep $version "*) ;; *) die "rg reports '$line', not ripgrep $version" ;; esac
echo "check: rg: $line"
"$rg" --version | grep -q '^PCRE2 .* is available' || die "rg has no PCRE2 (rg -P)"
got=$(printf 'a1b\na2c\n' | "$rg" --no-config -P '(?<=a)[0-9](?=b)')
[ "$got" = a1b ] || die "rg -P gives '$got', not a1b"
echo "check: rg -P (PCRE2) passes"

# A search in a temporary tree (a git repository, so that rg reads
# .gitignore). The path . and no stdin: rg does not read stdin.
t=$work/tree
mkdir -p "$t/.git" "$t/src/deep" "$t/build"
printf 'build/\n' > "$t/.gitignore"
printf 'alpha\nneedle one\n' > "$t/src/a.txt"
printf 'needle two\n' > "$t/src/deep/b.rs"
printf 'needle three\n' > "$t/build/c.txt"
printf 'needle four\n' > "$t/.hidden"
got=$(cd "$t" && "$rg" --no-config -n --sort path needle . < /dev/null)
want=$(printf './src/a.txt:2:needle one\n./src/deep/b.rs:1:needle two')
[ "$got" = "$want" ] || die "rg finds '$got', not '$want'"
got=$(cd "$t" && "$rg" --no-config -c -uuu --sort path needle . < /dev/null | tr '\n' ' ')
[ "$got" = "./.hidden:1 ./build/c.txt:1 ./src/a.txt:1 ./src/deep/b.rs:1 " ] || die "rg -uuu finds '$got'"
got=$(cd "$t" && "$rg" --no-config -l -t rust needle . < /dev/null)
[ "$got" = "./src/deep/b.rs" ] || die "rg -t rust finds '$got'"
echo "check: rg searches a tree, and skips .gitignore and hidden files"

# The binary in a scratch image: no libc, no file of the host.
if command -v docker > /dev/null 2>&1; then
    image=static-pkgs-check-ripgrep:$$
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/rg --version | head -1)
    case $line in "ripgrep $version" | "ripgrep $version "*) ;; *) die "rg reports '$line' in a scratch container" ;; esac
    echo "check: rg in a scratch container: $line"
else
    echo "check: no docker: the test in a scratch container does not run"
fi

python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/ripgrep-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: ripgrep $release linux-$arch: the assets pass"
