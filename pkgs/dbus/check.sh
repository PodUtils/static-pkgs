#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of dbus on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/dbus/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of D-Bus in ./bin (static ELF files that
# report the version of pkg.toml) and session.conf and system.conf in
# ./share/dbus-1. dbus-run-session starts a session bus with
# session.conf of the archive; dbus-send asks the bus for its names and
# calls a method; dbus-monitor sees a signal of dbus-send; dbus-uuidgen
# makes an ID. dbus-daemon reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="dbus-daemon dbus-send dbus-monitor dbus-launch dbus-run-session dbus-uuidgen
dbus-cleanup-sockets dbus-test-tool dbus-update-activation-environment"
# shellcheck disable=SC2046 # one word for each program.
ck_members dbus $(for p in $progs; do echo "./bin/$p"; done) ./share/dbus-1/session.conf \
    ./share/dbus-1/system.conf
ck_static
b=$root/bin
for p in $progs; do
    ck_line " $version" "$b/$p" --version
done
"$b/dbus-uuidgen" | grep -qx '[0-9a-f]\{32\}' || die "dbus-uuidgen gives no ID"
cat > "$work/bus.sh" <<'EOS'
#!/bin/sh
# In the session bus: the names of the bus, a method call, and a signal
# that dbus-monitor sees.
set -eu
b=$1 work=$2
"$b/dbus-send" --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.ListNames | grep -q '"org.freedesktop.DBus"'
"$b/dbus-send" --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.GetId | grep -q 'string "[0-9a-f]*"'
"$b/dbus-monitor" --session "type='signal',interface=org.example.Test" > "$work/mon.txt" 2>&1 &
m=$!
sleep 1
"$b/dbus-send" --session --type=signal /org/example org.example.Test.Ping string:hello
n=0
until grep -q 'string "hello"' "$work/mon.txt"; do
    n=$((n + 1))
    [ "$n" -le 50 ] || { kill "$m"; exit 1; }
    sleep 0.1
done
kill "$m"
EOS
"$b/dbus-run-session" --config-file="$root/share/dbus-1/session.conf" --dbus-daemon="$b/dbus-daemon" -- \
    sh "$work/bus.sh" "$b" "$work" || die "the test of the session bus fails"
echo "check: a session bus: dbus-send lists names and calls GetId; dbus-monitor sees a signal"
ck_scratch "D-Bus Message Bus Daemon $version" /bin/dbus-daemon --version
ck_end
