#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of curl on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/curl/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/curl, a static ELF that reports the version of
# pkg.toml, OpenSSL 4, and the features and protocols of the build. curl
# reads a file URL, and serves a local HTTP server of python3 when there
# is one. curl reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members curl ./bin/curl
ck_static
c=$root/bin/curl
ck_line "curl $version " "$c" --version
ck_line "OpenSSL/4." "$c" --version
for f in HTTP2 HTTP3 brotli zstd libz IDN PSL AsynchDNS SSL ECH HTTPS-proxy; do
    "$c" --version | grep '^Features:' | grep -qw "$f" || die "curl has no feature $f"
done
for p in http https scp sftp ws wss ftp ftps; do
    "$c" --version | grep '^Protocols:' | grep -qw "$p" || die "curl has no protocol $p"
done
echo "check: curl has the features and protocols of the build"
echo hello > "$work/f"
got=$("$c" -sS "file://$work/f")
[ "$got" = hello ] || die "curl reads '$got' from a file URL"
if command -v python3 > /dev/null 2>&1; then
    (cd "$work" && exec python3 -I -m http.server 28999 --bind 127.0.0.1 > /dev/null 2>&1) &
    srv=$!
    n=0
    until got=$("$c" -sS --compressed "http://127.0.0.1:28999/f" 2> /dev/null) || [ "$n" -ge 50 ]; do
        n=$((n + 1))
        sleep 0.1
    done
    kill "$srv"
    [ "$got" = hello ] || die "curl gets '$got' from a local HTTP server"
    echo "check: curl gets a file from a local HTTP server"
fi
ck_scratch "curl $version " /bin/curl --version
ck_end
