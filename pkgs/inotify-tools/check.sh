#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of inotify-tools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/inotify-tools/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/inotifywait and inotifywatch, each a static ELF,
# and the links fsnotifywait and fsnotifywatch. Each program reports the
# version of pkg.toml. inotifywait reports the creation of a file and
# inotifywatch counts events. inotifywait reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members inotify-tools ./bin/inotifywait ./bin/inotifywatch ./bin/fsnotifywait ./bin/fsnotifywatch
ck_static
b=$root/bin
ck_line "inotifywait $version" "$b/inotifywait" --help
ck_line "inotifywatch $version" "$b/inotifywatch" --help
ck_line "fsnotifywait $version" "$b/fsnotifywait" --help
ck_line "fsnotifywatch $version" "$b/fsnotifywatch" --help
mkdir "$work/w"
"$b/inotifywait" -q -t 20 -e create --format '%e %f' "$work/w" > "$work/ev.txt" &
ip=$!
n=0
until [ -s "$work/ev.txt" ] || [ "$n" -ge 20 ]; do
    : > "$work/w/f$n"
    sleep 1
    n=$((n + 1))
done
wait "$ip" || true
grep -q '^CREATE f' "$work/ev.txt" || die "inotifywait does not report a new file"
"$b/inotifywatch" -t 2 -e modify "$work/w" > "$work/stat.txt" 2>&1 &
wp=$!
sleep 1
echo x >> "$work/w/f0"
wait "$wp" || true
grep -q 'modify' "$work/stat.txt" || die "inotifywatch counts no event"
echo "check: inotifywait reports a new file; inotifywatch counts events"
ck_scratch "inotifywait $version" /bin/inotifywait --help
ck_end
