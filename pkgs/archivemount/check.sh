#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of archivemount on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/archivemount/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/archivemount, a static ELF file that reports
# the version 1c of upstream (pkg.toml writes it 1.3), its libarchive
# with each compression library, and libfuse 3. A mount needs /dev/fuse
# and the right to mount: the check runs no mount. archivemount reports
# its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members archivemount ./bin/archivemount
ck_static
b=$root/bin
[ "$version" = 1.3 ] || die "pkg.toml gives $version: change the version of upstream in this check"
upver=1c
# The text of the version is on stdout; libfuse writes the error of a
# missing fusermount3 to stderr.
"$b/archivemount" --version > "$work/v.txt" 2> /dev/null || true
grep -qx "archivemount version $upver" "$work/v.txt" || die "archivemount --version gives '$(head -n1 "$work/v.txt")'"
for f in zlib liblzma bz2lib liblz4 libzstd; do
    grep -q "^libarchive 3\..* $f/" "$work/v.txt" || die "the libarchive of archivemount has no $f"
done
grep -q '^FUSE library version 3\.' "$work/v.txt" || die "archivemount gives no version of libfuse 3"
echo "check: archivemount $upver, $(grep '^libarchive' "$work/v.txt" | cut -d' ' -f1,2), $(grep '^FUSE library' "$work/v.txt")"
if command -v docker > /dev/null 2>&1; then
    tar -C "$root" -cf - . | docker import - "$image" > /dev/null
    docker run --rm --network none "$image" /bin/archivemount --version 2> /dev/null | grep -qx "archivemount version $upver" ||
        die "archivemount --version in a scratch container does not give $upver"
    echo "check: /bin/archivemount --version in a scratch container gives $upver"
else
    echo "check: no docker command: skip the test in a scratch container"
fi
ck_end
