#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of netcat on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/netcat/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/nc, a static ELF. nc --version reports the
# version of pkg.toml (the patch of pkg.toml adds --version). nc sends
# data over TCP and over TLS (-c, with a certificate that openssl of the
# host makes) on 127.0.0.1, and over a socket of the file system (-U). nc
# reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members netcat ./bin/nc
ck_static
nc=$root/bin/nc
ck_line "nc (OpenBSD netcat) LibreSSL $version" "$nc" --version
command -v openssl > /dev/null 2>&1 || die "the check needs openssl on the host (the certificate of the TLS test)"
port=$((20000 + $$ % 20000))

# Start the server (the words: the options of nc -l) and send a line to
# it with the client (CLIENT: the options of nc before the address).
# Check that the server gets the line.
xfer() {
    x_srv=$1 x_cli=$2 x_addr=$3
    rm -f "$work/got"
    # shellcheck disable=SC2086 # the options are lists of words.
    "$nc" -l $x_srv > "$work/got" &
    x_pid=$!
    n=0
    while [ "$n" -lt 50 ]; do
        # shellcheck disable=SC2086 # the options are lists of words.
        if echo "line $x_addr" | "$nc" -N -w 5 $x_cli $x_addr 2> /dev/null; then break; fi
        n=$((n + 1))
        sleep 0.2
    done
    wait "$x_pid" || die "the server nc -l $x_srv fails"
    [ "$(cat "$work/got")" = "line $x_addr" ] || die "nc $x_cli $x_addr sends '$(cat "$work/got")'"
}
xfer "127.0.0.1 $port" "" "127.0.0.1 $port"
echo "check: nc sends a line over TCP"
xfer "-U $work/sock" "-U" "$work/sock"
echo "check: nc sends a line over a socket of the file system"
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost \
    -addext subjectAltName=DNS:localhost -keyout "$work/key.pem" -out "$work/cert.pem" 2> /dev/null ||
    die "openssl cannot make the certificate of the TLS test"
port=$((port + 1))
# The server also loads a CA file: name one (Ubuntu has no /etc/ssl/cert.pem).
xfer "-c -C $work/cert.pem -K $work/key.pem -R $work/cert.pem 127.0.0.1 $port" "-c -R $work/cert.pem -e localhost" "127.0.0.1 $port"
echo "check: nc -c sends a line over TLS and checks the certificate of the server"
ck_scratch "nc (OpenBSD netcat) LibreSSL $version" /bin/nc --version
ck_end
