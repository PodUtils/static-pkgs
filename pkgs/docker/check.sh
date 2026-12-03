#!/bin/sh
# The check of the mirror package docker (scripts/mirror-check.sh), the
# versions of the parts that are not of Moby, and a functional test with
# no root: containerd writes its default configuration, runc writes a
# rootless OCI spec, docker-init (tini) runs a command and gives its
# exit code, and docker and ctr list their commands.
#
#   CHECK_STATIC=PATH sh pkgs/docker/check.sh DIST RELEASE ARCH
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
sh "$here/../../scripts/mirror-check.sh" "$here" "$@"
die() { echo "check: $*" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$1/docker-$2-linux-$3.tar.gz" -C "$work"
b=$work/bin
# The versions of the parts of the bundle (pkg.toml, source.note).
for v in "containerd:--version:containerd github.com/containerd/containerd/v2 v2.4.2" \
    "ctr:--version:ctr github.com/containerd/containerd/v2 v2.4.2" \
    "containerd-shim-runc-v2:-v:v2.4.2" "runc:--version:runc version 1.5.3" \
    "docker-init:--version:tini version 0.19.0"; do
    p=${v%%:*} r=${v#*:}
    "$b/$p" "${r%%:*}" 2>&1 | grep -qF "${r#*:}" || die "$p ${r%%:*} does not report ${r#*:}"
    echo "check: $p: ${r#*:}"
done
"$b/containerd" config default > "$work/config.toml" || die "containerd config default fails"
grep -q '^version = ' "$work/config.toml" || die "containerd config default gives no version"
mkdir "$work/bundle"
(cd "$work/bundle" && "$b/runc" spec --rootless) || die "runc spec --rootless fails"
grep -q '"ociVersion"' "$work/bundle/config.json" || die "runc spec writes no OCI spec"
"$b/docker-init" -s -- true || die "docker-init does not run true"
rc=0
"$b/docker-init" -s -- sh -c 'exit 7' || rc=$?
[ "$rc" = 7 ] || die "docker-init gives the exit $rc, not 7"
"$b/docker" --help | grep -q 'container' || die "docker --help lists no container command"
"$b/ctr" --help | grep -q 'containers' || die "ctr --help lists no containers command"
"$b/dockerd" --help | grep -q -- '--data-root' || die "dockerd --help has no --data-root"
echo "check: containerd, runc, docker-init, docker, ctr and dockerd run with no root"
