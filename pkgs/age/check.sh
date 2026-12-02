#!/bin/sh
# Check the assets of a build of age on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/age/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the members
# ./bin/age and ./bin/age-keygen, static ELF files that report the version
# of pkg.toml. age-keygen makes a key, age encrypts a file to it and
# decrypts it again. Each binary reports its version in a scratch
# container (no file but the archive, no network). Each file of the
# static link with a copyleft licence has its source asset in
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

a=$dist/age-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$' | tr '\n' ' ')
[ "$members" = "./bin/age ./bin/age-keygen " ] || die "$a holds $members, not ./bin/age ./bin/age-keygen"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
for b in age age-keygen; do
    sh "$CHECK_STATIC" "$work/root/bin/$b"
    line=$("$work/root/bin/$b" --version)
    [ "$line" = "v$version" ] || die "$b reports '$line', not v$version"
    echo "check: $b: $line"
done

# A round trip: a new key, a file encrypted to its recipient, decrypted
# with the key.
"$work/root/bin/age-keygen" -o "$work/key.txt" 2> "$work/keygen.err"
recipient=$("$work/root/bin/age-keygen" -y "$work/key.txt")
case $recipient in age1*) ;; *) die "age-keygen -y gives '$recipient'" ;; esac
head -c 100000 /dev/urandom > "$work/plain"
"$work/root/bin/age" -r "$recipient" -o "$work/plain.age" "$work/plain"
"$work/root/bin/age" -d -i "$work/key.txt" -o "$work/plain.out" "$work/plain.age"
cmp -s "$work/plain" "$work/plain.out" || die "age does not decrypt the file that it encrypted"
"$work/root/bin/age" -a -r "$recipient" "$work/plain" | head -1 | grep -qx -- '-----BEGIN AGE ENCRYPTED FILE-----' ||
    die "age -a gives no armored file"
echo "check: age-keygen, age -r, age -d: the round trip passes"

# The binaries in a scratch image: no libc, no file of the host.
if command -v docker > /dev/null 2>&1; then
    image=static-pkgs-check-age:$$
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    for b in age age-keygen; do
        line=$(docker run --rm --network none "$image" "/bin/$b" --version)
        [ "$line" = "v$version" ] || die "$b reports '$line' in a scratch container"
        echo "check: $b in a scratch container: $line"
    done
else
    echo "check: no docker: the test in a scratch container does not run"
fi

python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/age-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: age $release linux-$arch: the assets pass"
