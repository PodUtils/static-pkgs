#!/bin/sh
# The check of a mirror package on the host that built it. A package runs
# it from its check.sh:
#
#   exec sh "$here/../../scripts/mirror-check.sh" "$here" DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates. For each
# binary of mirror.binaries: the member ./bin/NAME of the archive,
# check-static.sh (with mirror.multicall, each binary after the first is
# a symbolic link to the first), mirror.version-text (default: the version of pkg.toml)
# in the output of NAME mirror.version-args (default --version) for each
# binary of mirror.version-check (default: each binary), and the same run in a
# scratch container when docker is present. With mirror.extra, the
# archive also holds each ./DEST. Then scripts/pkg.py linked.
set -eu
[ "$#" -eq 4 ] || { echo "usage: mirror-check.sh PKGDIR DIST RELEASE ARCH" >&2; exit 2; }
pkgdir=$1 dist=$2 release=$3 arch=$4
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
root=$(cd "$(dirname "$0")/.." && pwd)
pkg() { python3 -I "$root/scripts/pkg.py" "$@"; }
name=$(pkg get "$pkgdir" name)
version=$(pkg get "$pkgdir" version)
bins=$(pkg get "$pkgdir" mirror.binaries)
# The binaries that report the version: mirror.version-check, or each one.
vbins=$(pkg get "$pkgdir" mirror.version-check 2> /dev/null || echo "$bins")
args=$(pkg get "$pkgdir" mirror.version-args 2> /dev/null || echo --version)
# The text that the version output holds: mirror.version-text, or the version.
text=$(pkg get "$pkgdir" mirror.version-text 2> /dev/null || echo "$version")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/$name-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
want=$(for b in $bins; do echo "./bin/$b"; done | sort)
# mirror.extra: each ./DEST is in the archive; the members under it are
# not in the list of the binaries.
tar -tzf "$a" | grep -v '/$' > "$work/members"
for e in $(pkg get "$pkgdir" mirror.extra 2> /dev/null || true); do
    d=./${e#*:}
    grep -qxF "$d" "$work/members" || grep -qF "$d/" "$work/members" || die "$a has no $d"
    awk -v d="$d" '$0 != d && index($0, d "/") != 1' "$work/members" > "$work/members.new"
    mv "$work/members.new" "$work/members"
done
got=$(sort "$work/members")
[ "$got" = "$want" ] || die "$a holds $(echo "$got" | tr '\n' ' '), not $(echo "$want" | tr '\n' ' ')"
tar -xzf "$a" -C "$work"
# mirror.multicall: each binary after the first is a symbolic link to it.
if [ "$(pkg get "$pkgdir" mirror.multicall 2> /dev/null)" = True ]; then
    first=$(echo "$bins" | head -n1)
    for b in $bins; do
        [ "$b" = "$first" ] || [ "$(readlink "$work/bin/$b")" = "$first" ] || die "./bin/$b is not a link to $first"
    done
fi
for b in $bins; do
    sh "$CHECK_STATIC" "$work/bin/$b"
done
for b in $vbins; do
    # shellcheck disable=SC2086 # the words of mirror.version-args.
    line=$("$work/bin/$b" $args 2>&1 | grep -F "$text" | head -1 || true)
    [ -n "$line" ] || die "$b $args does not report $text"
    echo "check: $b: $line"
done
if command -v docker > /dev/null 2>&1 && docker info > /dev/null 2>&1; then
    image=static-pkgs-check-$name-$$
    tar -C "$work" -c bin | docker import - "$image" > /dev/null
    for b in $vbins; do
        # shellcheck disable=SC2086 # the words of mirror.version-args.
        line=$(docker run --rm --network none "$image" "/bin/$b" $args 2>&1 | grep -F "$text" | head -1 || true)
        [ -n "$line" ] || { docker rmi -f "$image" > /dev/null; die "$b does not report $text in a scratch container"; }
        echo "check: $b in a scratch container: $line"
    done
    docker rmi -f "$image" > /dev/null
else
    echo "check: no docker: the run in a scratch container is skipped"
fi
pkg linked "$pkgdir" "$dist/$name-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: $name $release linux-$arch: the assets pass"
