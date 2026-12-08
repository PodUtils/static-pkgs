#!/bin/sh
# The go command of the build of Apptainer: build.sh puts a copy of this
# file first in PATH with the name go, and GOWRAP_REAL names the go of
# Alpine. The Makefile of Apptainer links each program with the same
# -ldflags. For "go build ... -o OUT", this file adds to the value of
# -ldflags=: -tmpdir=/work/build/golink/NAME (the linker keeps
# the objects that it gives to GNU ld) and -Wl,-Map=/work/maps/NAME.map
# in -extldflags (the map of GNU ld). NAME is the base name of OUT.
# scripts/link-inputs.py then reads each input file of the link. It also
# adds -X of the version of the CNI plugins (GOWRAP_CNI_VERSION): with no
# value, a plugin reports "version unknown"; the other programs have no
# such variable, and the linker ignores it. Each other command goes to
# the go of Alpine with no change.
set -eu
real=${GOWRAP_REAL:?the path of the go of Alpine}
cni=${GOWRAP_CNI_VERSION:?the version of the module of the CNI plugins}
[ "${1:-}" = build ] || exec "$real" "$@"
out='' prev=''
for a in "$@"; do
    [ "$prev" != -o ] || out=$a
    prev=$a
done
[ -n "$out" ] || exec "$real" "$@"
n=$(basename "$out")
d=/work/build/golink/$n
rm -rf "$d"
mkdir -p "$d" /work/maps
seen=0 first=1
for a in "$@"; do
    if [ "$first" = 1 ]; then
        set --
        first=0
    fi
    case $a in
        -ldflags=*"-extldflags '"*)
            x="-X github.com/containernetworking/plugins/pkg/utils/buildversion.BuildVersion=$cni"
            a=$(printf '%s\n' "$a" | sed "s|-extldflags '|$x -tmpdir=$d -extldflags '-Wl,-Map=/work/maps/$n.map |")
            seen=1
            ;;
    esac
    set -- "$@" "$a"
done
[ "$seen" = 1 ] || { echo "gowrap: go build -o $out has no -ldflags with -extldflags" >&2; exit 1; }
exec "$real" "$@"
