#!/bin/sh
# The check of the mirror package cargo-zigbuild
# (scripts/mirror-check.sh), and a functional test: cargo-zigbuild lists
# its commands, and "cargo-zigbuild zig cc" runs "zig cc" of PATH with the
# arguments (a stand-in zig of the test records them).
#
#   CHECK_STATIC=PATH sh pkgs/cargo-zigbuild/check.sh DIST RELEASE ARCH
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
sh "$here/../../scripts/mirror-check.sh" "$here" "$@"
die() { echo "check: $*" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$1/cargo-zigbuild-$2-linux-$3.tar.gz" -C "$work"
b=$work/bin/cargo-zigbuild
"$b" --help | grep -q '^  zigbuild ' || die "cargo-zigbuild --help has no zigbuild command"
mkdir "$work/fake"
# shellcheck disable=SC2016 # the words of the stand-in zig expand when it runs.
printf '#!/bin/sh\nif [ "$1" = version ]; then echo 0.17.1; exit 0; fi\necho "zig-args: $*"\n' > "$work/fake/zig"
chmod 0755 "$work/fake/zig"
got=$(PATH="$work/fake:$PATH" "$b" zig cc -- -c hello.c 2>&1)
[ "$got" = "zig-args: cc -c hello.c" ] || die "cargo-zigbuild zig cc gives '$got'"
echo "check: cargo-zigbuild runs zig cc with the arguments"
