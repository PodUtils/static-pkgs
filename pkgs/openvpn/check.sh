#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of OpenVPN on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/openvpn/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/openvpn, a static ELF. openvpn reports the
# version of pkg.toml with SSL, LZO, LZ4 and DCO. openvpn makes a static
# key, lists the ciphers of OpenSSL and runs its crypto self-test with
# AES-256-GCM and ChaCha20-Poly1305. openvpn reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members openvpn ./bin/openvpn
ck_static
b=$root/bin
ck_line "OpenVPN $version " "$b/openvpn" --version
"$b/openvpn" --version | head -n1 > "$work/v.txt"
for f in '[SSL (OpenSSL)]' '[LZO]' '[LZ4]' '[DCO]'; do
    grep -qF "$f" "$work/v.txt" || die "openvpn has no $f"
done
"$b/openvpn" --genkey secret "$work/key" > /dev/null || die "openvpn --genkey fails"
"$b/openvpn" --show-ciphers | grep -q 'AES-256-GCM' || die "openvpn --show-ciphers fails"
for c in AES-256-GCM CHACHA20-POLY1305; do
    "$b/openvpn" --test-crypto --secret "$work/key" --cipher "$c" --data-ciphers "$c" > "$work/t.txt" 2>&1 ||
        { tail -n 5 "$work/t.txt" >&2; die "openvpn --test-crypto with $c fails"; }
done
echo "check: openvpn makes a key, lists ciphers and passes --test-crypto"
ck_scratch "OpenVPN $version " /bin/openvpn --version
ck_end
