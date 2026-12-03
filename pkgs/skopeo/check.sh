#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of skopeo on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/skopeo/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/skopeo, a static ELF that reports the version
# of pkg.toml. skopeo copies an OCI image of a test (a layer of a file)
# to a directory and back, and inspects it. skopeo reports its version in
# a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members skopeo ./bin/skopeo
ck_static
s=$root/bin/skopeo
ck_line "skopeo version $version" "$s" --version
# An OCI layout of one layer, made with tar, gzip and sha256sum.
o=$work/oci
mkdir -p "$o/blobs/sha256" "$work/l"
echo hello > "$work/l/f"
tar -C "$work/l" -cf - f | gzip -n > "$work/layer.tgz"
ls=$(sha256sum < "$work/layer.tgz" | cut -c1-64)
lsize=$(wc -c < "$work/layer.tgz")
diff=$(gzip -dc "$work/layer.tgz" | sha256sum | cut -c1-64)
cp "$work/layer.tgz" "$o/blobs/sha256/$ls"
printf '{"architecture":"amd64","os":"linux","rootfs":{"type":"layers","diff_ids":["sha256:%s"]},"config":{}}' "$diff" > "$work/config"
cs=$(sha256sum < "$work/config" | cut -c1-64)
csize=$(wc -c < "$work/config")
cp "$work/config" "$o/blobs/sha256/$cs"
printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[{"mediaType":"application/vnd.oci.image.layer.v1.tar+gzip","digest":"sha256:%s","size":%s}]}' \
    "$cs" "$csize" "$ls" "$lsize" > "$work/manifest"
ms=$(sha256sum < "$work/manifest" | cut -c1-64)
msize=$(wc -c < "$work/manifest")
cp "$work/manifest" "$o/blobs/sha256/$ms"
printf '{"imageLayoutVersion":"1.0.0"}' > "$o/oci-layout"
printf '{"schemaVersion":2,"manifests":[{"mediaType":"application/vnd.oci.image.manifest.v1+json","digest":"sha256:%s","size":%s,"annotations":{"org.opencontainers.image.ref.name":"t"}}]}' "$ms" "$msize" > "$o/index.json"
"$s" --insecure-policy copy --quiet "oci:$o:t" "dir:$work/d"
"$s" --insecure-policy copy --quiet "dir:$work/d" "oci:$work/oci2:t"
"$s" inspect --raw "oci:$work/oci2:t" | grep -q "sha256:$ls" || die "skopeo does not keep the layer"
echo "check: skopeo copies an OCI image to a directory and back, and inspects it"
ck_scratch "skopeo version $version" /bin/skopeo --version
python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/$name-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: $name $release linux-$arch: the assets pass"
