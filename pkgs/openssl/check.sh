#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of the openssl command on the host that
# built them.
#
#   CHECK_STATIC=PATH sh pkgs/openssl/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/openssl, a static ELF that reports the version
# of pkg.toml. openssl makes a key and a certificate, signs and verifies
# a file, runs a TLS 1.3 server and client on a local port, and loads the
# legacy provider. It reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members openssl ./bin/openssl
ck_static
o=$root/bin/openssl
ck_line "OpenSSL $version " "$o" version
"$o" version -a | grep -q 'OPENSSLDIR: "/etc/ssl"' || die "OPENSSLDIR is not /etc/ssl"
"$o" list -providers -provider legacy -provider default | grep -q legacy || die "openssl has no legacy provider"
"$o" list -cipher-algorithms -provider legacy | grep -qi 'RC5' || die "openssl has no RC5"
"$o" req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout "$work/k.pem" \
    -out "$work/c.pem" -subj /CN=localhost -days 1 2> /dev/null
echo hello > "$work/f"
"$o" dgst -sha256 -sign "$work/k.pem" -out "$work/f.sig" "$work/f"
"$o" x509 -in "$work/c.pem" -pubkey -noout > "$work/pub.pem"
"$o" dgst -sha256 -verify "$work/pub.pem" -signature "$work/f.sig" "$work/f" | grep -q 'Verified OK' ||
    die "openssl does not verify a signature"
echo "check: openssl makes a key and a certificate, signs and verifies"
"$o" s_server -accept 127.0.0.1:28443 -cert "$work/c.pem" -key "$work/k.pem" -www -tls1_3 -quiet > /dev/null 2>&1 &
srv=$!
n=0
got=
until [ "$n" -ge 50 ]; do
    got=$(echo | "$o" s_client -connect 127.0.0.1:28443 -tls1_3 -CAfile "$work/c.pem" -verify_return_error 2>&1) && break
    n=$((n + 1))
    sleep 0.1
done
kill "$srv"
echo "$got" | grep -q 'Verify return code: 0 (ok)' || { echo "$got" >&2; die "TLS 1.3 to s_server fails"; }
echo "check: s_client verifies a TLS 1.3 session of s_server"
ck_scratch "OpenSSL $version " /bin/openssl version
ck_end
