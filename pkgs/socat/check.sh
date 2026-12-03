#!/bin/sh
# Check the assets of a build of socat on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/socat/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/socat, a static ELF that reports the version of pkg.toml (socat
# has -V, not --version). socat moves bytes between two pipes, and through
# a UNIX socket. socat reports its version in an empty container (scratch)
# with no network; with no docker command, the check tells so and skips
# this step. Each file of the static link with a copyleft licence has its
# source asset in DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
version_re=$(echo "$version" | sed 's/\./\\./g')
work=$(mktemp -d)
image=static-pkgs-check-socat-$$
trap 'rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/socat-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/socat" ] || die "$a holds $members, not ./bin/socat"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
socat=$work/root/bin/socat
sh "$CHECK_STATIC" "$socat"
line=$("$socat" -V | grep '^socat version')
"$socat" -V | grep -q '#define WITH_OPENSSL 1' || die "socat has no OpenSSL"
echo "check: socat has the addresses of OpenSSL (WITH_OPENSSL)"
echo "$line" | grep -Eq "^socat version $version_re on " || die "socat reports '$line', not $version"
echo "check: socat: $line"

out=$(echo hello | "$socat" -u STDIN STDOUT)
[ "$out" = hello ] || die "socat gives '$out' from STDIN to STDOUT"
# A listener on a UNIX socket writes what it gets to a file.
"$socat" -u "UNIX-LISTEN:$work/s" "CREATE:$work/got" &
pid=$!
n=0
while [ ! -S "$work/s" ]; do
    n=$((n + 1))
    [ "$n" -le 50 ] || { kill "$pid" 2> /dev/null || true; die "socat makes no UNIX socket"; }
    sleep 0.1
done
echo "through a socket" | "$socat" -u STDIN "UNIX-CONNECT:$work/s"
wait "$pid" || die "the listener of socat fails"
[ "$(cat "$work/got")" = "through a socket" ] || die "socat gives '$(cat "$work/got")' through a UNIX socket"
echo "check: socat moves bytes between pipes and through a UNIX socket"

if command -v docker > /dev/null 2>&1; then
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/socat -V | grep '^socat version')
    echo "$line" | grep -Eq "^socat version $version_re on " || die "socat in a scratch container reports '$line'"
    echo "check: socat in a scratch container: $line"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/socat-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: socat $release linux-$arch: the assets pass"
