#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of slirp4netns on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/slirp4netns/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/slirp4netns, a static ELF file that reports the
# version of pkg.toml and the versions of libslirp and libseccomp of
# pkg.toml. A network needs a user and network namespace (unshare -rn,
# nsenter of util-linux) and /dev/net/tun: the check runs it only when
# `unshare -rn true` works on the host. slirp4netns reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members slirp4netns ./bin/slirp4netns
ck_static
s=$root/bin/slirp4netns
ck_line "slirp4netns version $version" "$s" --version
"$s" --version > "$work/v.txt"
grep -qx "libslirp: 4\.[0-9.]*" "$work/v.txt" || die "slirp4netns gives no version of libslirp"
grep -qx "libseccomp: 2\.[0-9.]*" "$work/v.txt" || die "slirp4netns gives no version of libseccomp"
echo "check: slirp4netns links $(grep '^lib' "$work/v.txt" | tr '\n' ' ')"
if "$s" --enable-seccomp > "$work/out.txt" 2>&1; then
    die "slirp4netns runs with no PID and no tap name"
fi
grep -qi 'usage' "$work/out.txt" || die "slirp4netns with no PID gives '$(head -n1 "$work/out.txt")'"
# A network namespace of a user namespace (no root): slirp4netns makes
# tap0 in it, and the namespace gets the address of the guest.
if command -v unshare > /dev/null 2>&1 && command -v nsenter > /dev/null 2>&1 && unshare -rn true 2> /dev/null && [ -c /dev/net/tun ]; then
    unshare -rn sh -c 'sleep 10' &
    ns=$!
    sleep 1
    "$s" --configure --mtu=65520 --disable-host-loopback --enable-seccomp "$ns" tap0 > "$work/slirp.log" 2>&1 &
    sl=$!
    n=0
    until nsenter -U -n -t "$ns" --preserve-credentials cat /proc/net/fib_trie 2> /dev/null | grep -q '10\.0\.2\.100'; do
        n=$((n + 1))
        [ "$n" -le 50 ] || { cat "$work/slirp.log" >&2; kill "$sl" "$ns" 2> /dev/null; die "tap0 has no address 10.0.2.100"; }
        sleep 0.1
    done
    kill "$sl" "$ns" 2> /dev/null || true
    wait 2> /dev/null || true
    echo "check: slirp4netns configures tap0 (10.0.2.100) in a network namespace"
else
    echo "check: no user namespace or /dev/net/tun: skip the test of a network namespace"
fi
ck_scratch "slirp4netns version $version" /bin/slirp4netns --version
ck_end
