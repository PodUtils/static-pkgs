#!/bin/sh
# Build the package NAME for the host ARCH in its pinned container.
#
#   sh scripts/build.sh NAME RELEASE ARCH OUTDIR
#
# RELEASE is the version of pkgs/NAME/pkg.toml, or VERSION.N for a
# rebuild. The container (build.image, pinned by digest) runs
# pkgs/NAME/<build.script> with pkgs/NAME read-only at /recipe, scripts/
# read-only at /scripts (the shared helpers, as link-inputs.py), pkgs/
# read-only at /pkgs (the recipe of a variant runs the script of its base
# package, as pkgs/qemu-pcache runs /pkgs/qemu/build.sh), OUTDIR at
# /out, and the values of `scripts/pkg.py env`, through
# scripts/prelude.sh. The assets go to OUTDIR/dist, the source archives to
# OUTDIR/source. A host of build.cross builds in the container of amd64.
# Then scripts/check-scripts.py checks each script of the archives against
# pkgs/NAME/scripts.txt. STATIC_PKGS_CACHE: a directory of the host for
# the shared build cache, mounted at /cache (scripts/prelude.sh).
#
# STATIC_PKGS_DOCKER_ARGS: more words for `docker run`, split at blanks
# (for example the proxy of a local build). Do not put a credential in it:
# docker shows its arguments to each user of the host.
#
# Exit 2 for a usage error; else the exit code of the failed step.
set -eu
[ "$#" -eq 4 ] || { echo "usage: build.sh NAME RELEASE ARCH OUTDIR" >&2; exit 2; }
name=$1 release=$2 arch=$3 out=$4
root=$(cd "$(dirname "$0")/.." && pwd)
pkgdir=$root/pkgs/$name
[ -f "$pkgdir/pkg.toml" ] || { echo "build: no package $name ($pkgdir/pkg.toml)" >&2; exit 2; }
pkg() { python3 -I "$root/scripts/pkg.py" "$@"; }

script=$(pkg get "$pkgdir" build.script)
mkdir -p "$out"
out=$(cd "$out" && pwd)
[ -z "$(find "$out" -mindepth 1 -maxdepth 1)" ] || { echo "build: $out is not empty" >&2; exit 2; }
envfile=$out/.env
pkg env "$pkgdir" "$release" "$arch" > "$envfile"
image=$(pkg get "$pkgdir" build.image)
platform=$(pkg host "$arch" platform)
if grep -qx 'PKG_CROSS=1' "$envfile"; then
    # A host of build.cross: the container of amd64 builds with a cross
    # compiler, and runs the programs of the host with qemu-user.
    platform=$(pkg host amd64 platform)
else
    # A host that the image of pkg.toml does not have (loongarch64): the
    # image of the minirootfs of the same Alpine release
    # (scripts/rootfs.sh).
    rootfs=$(sh "$root/scripts/rootfs.sh" image "$arch")
    [ -z "$rootfs" ] || image=$rootfs
fi
echo "PKG_OUT_OWNER=$(id -u):$(id -g)" >> "$envfile"
# The shared build cache (scripts/prelude.sh): a directory of the host,
# mounted at /cache, when STATIC_PKGS_CACHE names one.
cache=${STATIC_PKGS_CACHE:-}
if [ -n "$cache" ]; then
    mkdir -p "$cache"
    cache=$(cd "$cache" && pwd)
fi
echo "build: $name $release for $arch in $image ($platform)"
sed 's/^/build: /' "$envfile"

# shellcheck disable=SC2086 # STATIC_PKGS_DOCKER_ARGS is a list of words.
docker run --rm --platform "$platform" --env-file "$envfile" \
    -v "$pkgdir:/recipe:ro" -v "$root/scripts:/scripts:ro" -v "$root/pkgs:/pkgs:ro" -v "$out:/out" \
    ${cache:+-v "$cache:/cache"} ${STATIC_PKGS_DOCKER_ARGS:-} \
    "$image" /bin/sh /scripts/prelude.sh "/recipe/$script"
rm -f "$envfile"
ls -l "$out/dist" "$out/source"
# Each script of each archive (a file with #!) must be in
# pkgs/NAME/scripts.txt (T-022). A Windows pseudo-host (windows-amd64,
# T-033) has no archive .tar.gz.
set -- "$out"/dist/*.tar.gz
if [ -f "$1" ]; then
    python3 -I "$root/scripts/check-scripts.py" "$pkgdir" "$@"
else
    case $arch in windows-*) echo "build: $arch has no archive .tar.gz: no script to check" ;; *) echo "build: no archive in $out/dist" >&2; exit 1 ;; esac
fi
