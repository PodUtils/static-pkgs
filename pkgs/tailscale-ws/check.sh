#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of tailscale-ws on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/tailscale-ws/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/tailscaled, ./bin/tailscale and ./bin/derper,
# static ELF files that report the version of pkg.toml. tailscaled starts
# in userspace mode with the state in memory (no root, no TUN device, no
# login), and tailscale reads its state (NeedsLogin) through the socket.
# tailscale reports its version in a scratch container with no network.
# The Windows pseudo-host windows-amd64 has its own check (check-windows.sh).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
case ${3:-} in windows-*) exec sh "$here/check-windows.sh" "$@" ;; esac
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
# armv6 under qemu-user: the CPU arm1176 (ARMv6, VFPv2, no NEON), as build.sh.
[ "$arch" != armv6 ] || export QEMU_CPU=arm1176
ck_members tailscale-ws ./bin/tailscaled ./bin/tailscale ./bin/derper
ck_static
b=$root/bin
ck_line "$version" "$b/tailscale" --version
ck_line "$version" "$b/tailscaled" --version
ck_line "$version-t" "$b/derper" --version
# The long version has the commit of upstream (-t) and the patch queue
# (-g, "other commit": the git tree ID of patches/).
long=$("$b/tailscale" --version | sed -n 's/^  long version: //p')
case $long in "$version"-t[0-9a-f]*-g[0-9a-f]*) ;; *) die "tailscale --version gives the long version '$long'" ;; esac
"$b/tailscale" --version | grep -q '^  other commit: [0-9a-f]\{40\}$' || die "tailscale --version has no patch queue"
echo "check: long version $long"

# The capability probe must work without an account or a network.
caps=$("$b/tailscaled" userspace --capabilities)
for feature in userspace-v1 browser ephemeral in-process standard relay pinned-tailscale-ssh trial timings relay-mint-v1 daemon-relay-mint-v1; do
    case " $caps " in *" $feature "*) ;; *) die "no capability $feature" ;; esac
done
if "$b/tailscaled" userspace > "$work/no-profile" 2>&1; then
    die "userspace started without an approved profile"
fi
grep -q 'select an approved profile' "$work/no-profile" || die "wrong profile diagnostic"
echo "check: $caps"

# A start of tailscaled in userspace mode: no root and no login.
mkdir "$work/state"
"$b/tailscaled" --tun=userspace-networking --state=mem: --statedir="$work/state" \
    --socket="$work/tailscaled.sock" --port=0 --no-logs-no-support > "$work/tailscaled.log" 2>&1 &
pid=$!
n=0
state=
while [ "$n" -lt 30 ]; do
    state=$("$b/tailscale" --socket="$work/tailscaled.sock" status --json 2> /dev/null |
        sed -n 's/^  "BackendState": "\([A-Za-z]*\)",$/\1/p') || true
    [ -z "$state" ] || break
    sleep 1
    n=$((n + 1))
done
rc=0
if [ "$state" = NeedsLogin ]; then
    if "$b/tailscale" --socket="$work/tailscaled.sock" status --json > "$work/status.json" &&
        "$b/tailscale" --socket="$work/tailscaled.sock" debug metrics > "$work/metrics" &&
        python3 -I "$here/check-rx-status.py" "$work/status.json" "$work/metrics"; then
        :
    else
        rc=1
    fi
fi
kill "$pid" 2> /dev/null || true
wait "$pid" 2> /dev/null || true
[ "$rc" -eq 0 ] || die "daemon status check failed"
if [ "$state" != NeedsLogin ]; then
    tail -n 40 "$work/tailscaled.log" >&2
    die "tailscaled in userspace mode gives the state '$state', not NeedsLogin"
fi
echo "check: tailscaled in userspace mode starts; tailscale status: $state"
ck_scratch "$version" /bin/tailscale --version
ck_end
