#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of Unbound on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/unbound/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/unbound, unbound-anchor, unbound-checkconf,
# unbound-control and unbound-host, each a static ELF. unbound reports the
# version of pkg.toml and its options; unbound-checkconf accepts a
# configuration; unbound starts its service on a local port. unbound reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members unbound ./bin/unbound ./bin/unbound-anchor ./bin/unbound-checkconf ./bin/unbound-control ./bin/unbound-host
ck_static
b=$root/bin
"$b/unbound" -V | grep -qx "Version $version" || die "unbound -V is not $version"
echo "check: unbound: Version $version"
"$b/unbound" -V | grep -q 'with-libnghttp2' || die "unbound has no nghttp2"
cat > "$work/u.conf" <<EOD
server:
  interface: 127.0.0.1
  port: 25353
  do-daemonize: no
  username: ""
  chroot: ""
  directory: "$work"
  pidfile: "$work/u.pid"
  use-syslog: no
  local-zone: "t.test." static
  local-data: "a.t.test. IN A 192.0.2.7"
remote-control:
  control-enable: no
EOD
"$b/unbound-checkconf" "$work/u.conf" | grep -q 'no errors' || die "unbound-checkconf fails"
"$b/unbound" -c "$work/u.conf" > "$work/u.log" 2>&1 &
srv=$!
n=0
until grep -q 'start of service' "$work/u.log" || [ "$n" -ge 50 ]; do n=$((n + 1)); sleep 0.1; done
kill "$srv"
grep -q 'start of service' "$work/u.log" || { cat "$work/u.log" >&2; die "unbound does not start"; }
echo "check: unbound-checkconf accepts a configuration; unbound starts its service"
ck_scratch "Version $version" /bin/unbound -V
ck_end
