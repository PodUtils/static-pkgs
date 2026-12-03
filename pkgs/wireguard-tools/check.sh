#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of wireguard-tools on the host that built
# them.
#
#   CHECK_STATIC=PATH sh pkgs/wireguard-tools/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/wg (a static ELF) and ./bin/wg-quick (a bash
# script). wg reports the version of pkg.toml, makes a private key, its
# public key and a pre-shared key. wg reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members wireguard-tools ./bin/wg ./bin/wg-quick
ck_static
b=$root/bin
ck_line "wireguard-tools v$version " "$b/wg" --version
k=$("$b/wg" genkey)
p=$(echo "$k" | "$b/wg" pubkey)
echo "$p" | grep -Eq '^[A-Za-z0-9+/]{43}=$' || die "wg pubkey gives '$p'"
[ "$(echo "$k" | "$b/wg" pubkey)" = "$p" ] || die "wg pubkey is not stable"
"$b/wg" genpsk | grep -Eq '^[A-Za-z0-9+/]{43}=$' || die "wg genpsk gives no key"
head -n1 "$b/wg-quick" | grep -qx '#!/bin/bash' || die "wg-quick is not the bash script"
echo "check: wg makes keys; wg-quick is the bash script"
ck_scratch "wireguard-tools v$version " /bin/wg --version
ck_end
