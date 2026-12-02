#!/bin/sh
# Check the assets of a build of tmux on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/tmux/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The binary archive holds the one member
# ./bin/tmux, a static ELF that reports the version of pkg.toml. tmux
# starts a server on a socket in a temporary directory, runs a command in
# a pane, attaches a client with TERM=xterm-256color, and stops the
# server. tmux reports its version in an empty container (scratch) with
# no network; with no docker command, the check tells so and skips this
# step. Each file of the static link with a copyleft licence has its
# source asset in DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
work=$(mktemp -d)
image=static-pkgs-check-tmux-$$
sock=$work/tmux.sock
cleanup() {
    [ ! -S "$sock" ] || "$work/root/bin/tmux" -S "$sock" kill-server > /dev/null 2>&1 || true
    rm -rf "$work"
    docker rmi -f "$image" > /dev/null 2>&1 || true
}
trap cleanup EXIT
die() { echo "check: $*" >&2; exit 1; }

# Wait until the command gives the line WANT: 5 seconds at most.
until_line() {
    want=$1
    shift
    n=0
    until [ "$("$@" 2> /dev/null)" = "$want" ]; do
        n=$((n + 1))
        [ "$n" -le 50 ] || return 1
        sleep 0.1
    done
}

a=$dist/tmux-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
members=$(tar -tzf "$a" | grep -v '/$')
[ "$members" = "./bin/tmux" ] || die "$a holds $members, not ./bin/tmux"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
tmux=$work/root/bin/tmux
sh "$CHECK_STATIC" "$tmux"
line=$("$tmux" -V)
[ "$line" = "tmux $version" ] || die "tmux reports '$line', not tmux $version"
echo "check: tmux: $line"

# A server with a session; a pane runs a command, and its output is in the
# pane. A second session runs a client that attaches to the first one.
# shellcheck disable=SC2016 # the shell in the pane expands it.
"$tmux" -S "$sock" -f /dev/null new-session -d -s a -x 80 -y 24 \
    sh -c 'echo "pane says $((6 * 7))"; exec sleep 60'
until_line "pane says 42" sh -c "\"\$0\" -S \"\$1\" capture-pane -p -t a | grep -v '^\$'" "$tmux" "$sock" ||
    die "the pane of tmux gives no output"
"$tmux" -S "$sock" -f /dev/null new-session -d -s b -x 80 -y 24 \
    env -u TMUX TERM=xterm-256color "$tmux" -S "$sock" -f /dev/null attach -t a
until_line xterm-256color "$tmux" -S "$sock" list-clients -F '#{client_termname}' || {
    "$tmux" -S "$sock" capture-pane -p -t b >&2
    die "no client of xterm-256color attaches"
}
[ "$("$tmux" -S "$sock" list-sessions -F '#{session_name}' | tr '\n' ' ')" = "a b " ] || die "tmux has not the sessions a and b"
"$tmux" -S "$sock" kill-server
echo "check: tmux runs a server, a pane and an attached client"

if command -v docker > /dev/null 2>&1; then
    tar -C "$work/root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/tmux -V)
    [ "$line" = "tmux $version" ] || die "tmux in a scratch container reports '$line'"
    echo "check: tmux in a scratch container: $line"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/tmux-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: tmux $release linux-$arch: the assets pass"
