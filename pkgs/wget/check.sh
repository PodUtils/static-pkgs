#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU Wget on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/wget/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/wget, a static ELF that reports the version of
# pkg.toml, its features (https, openssl, psl, iri, cares) and the
# libraries of its link (pcre2, zlib). wget gets a file of a local HTTP server of python3, when the host
# has python3. wget reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members wget ./bin/wget
ck_static
b=$root/bin
ck_line "GNU Wget $version " "$b/wget" --version
for f in +https +ssl/openssl +psl +iri +cares -lpcre2-8 -lz; do
    "$b/wget" --version | grep -q -- "$f" || die "wget has no $f"
done
echo "check: wget has the features of the build"
echo hello > "$work/f"
if command -v python3 > /dev/null 2>&1; then
    (cd "$work" && exec python3 -I -m http.server 28998 --bind 127.0.0.1 > /dev/null 2>&1) &
    srv=$!
    n=0
    until got=$("$b/wget" -q -O - "http://127.0.0.1:28998/f" 2> /dev/null) || [ "$n" -ge 50 ]; do
        n=$((n + 1))
        sleep 0.1
    done
    kill "$srv"
    [ "$got" = hello ] || die "wget gets '$got' from a local HTTP server"
    echo "check: wget gets a file from a local HTTP server"
fi
ck_scratch "GNU Wget $version " /bin/wget --version
ck_end
