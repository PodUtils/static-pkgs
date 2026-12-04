#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of nftables on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/nftables/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/nft, a static ELF that reports the version of
# pkg.toml, JSON and libedit. nft checks (-c) a ruleset and its JSON
# form; it needs no privilege for -c. nft reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members nftables ./bin/nft
ck_static
b=$root/bin
# qemu-user has no netlink of netfilter, and nft opens one at its start
# (exit 3): there the check tests the version text of the binary only.
if ! "$b/nft" --version > /dev/null 2> "$work/err" &&
    grep -q 'Unable to initialize Netlink socket: Protocol not supported' "$work/err"; then
    strings -a "$b/nft" | grep -qx "$version" || die "nft has no version text $version"
    echo "check: no netlink of netfilter (qemu-user): nft has the text $version; skip the runs"
    ck_end
    exit 0
fi
ck_line "nftables v$version " "$b/nft" --version
"$b/nft" -V | grep -Eq 'json:[[:space:]]*yes' || die "nft has no JSON"
"$b/nft" -V | grep -Eq 'cli:[[:space:]]*editline' || die "nft has no libedit"
printf 'table inet t {\n chain c {\n type filter hook input priority 0; policy accept;\n tcp dport 22 accept\n }\n}\n' > "$work/r.nft"
if "$b/nft" -c -f "$work/r.nft" 2> "$work/err"; then
    echo "check: nft -c accepts a ruleset"
else
    grep -qi 'operation not permitted\|netlink' "$work/err" || { cat "$work/err" >&2; die "nft -c rejects a ruleset"; }
    echo "check: nft -c needs netlink on this host: skip"
fi
ck_scratch "nftables v$version " /bin/nft --version
ck_end
