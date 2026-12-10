#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work, version and arch.
# Check the assets of a build of gvx on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/gvx/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/rungvx, a static ELF that reports the tag of
# pkg.toml with the patches (TAG+dirty) and its commit. rungvx, as the user
# of the check, runs a sandbox (systrap) of an OCI image archive with no
# network: the image is the rungvx of the archive, and the guest reports
# the same version. A second sandbox has its eth0 on a Unix socket of a
# test (--link-socket, patch 478). rungvx reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members gvx ./bin/rungvx
ck_static
r=$root/bin/rungvx
commit=$(python3 -I "$here/../../scripts/pkg.py" get "$here" source.commit)
ck_line "rungvx v$version+dirty" "$r" --version
"$r" version > "$work/version.txt"
grep -qx "commit $commit (.*) modified" "$work/version.txt" || die "rungvx version gives no commit $commit"
"$r" run -h 2>&1 | grep -q -- '-link-socket' || die "rungvx run has no --link-socket (patch 478)"
echo "check: rungvx version gives the commit $commit and the patches"

# An OCI image layout of one layer (bin/rungvx), made with tar, gzip and
# sha256sum, in an archive: rungvx runs it with no registry.
goarch=$(python3 -I "$here/../../scripts/pkg.py" host "$arch" platform | sed 's|^linux/||')
o=$work/oci
mkdir -p "$o/blobs/sha256" "$work/l/bin"
cp "$r" "$work/l/bin/rungvx"
tar -C "$work/l" --owner=0 --group=0 --numeric-owner -cf - bin | gzip -n > "$work/layer.tgz"
ls=$(sha256sum < "$work/layer.tgz" | cut -c1-64)
lsize=$(wc -c < "$work/layer.tgz")
diff=$(gzip -dc "$work/layer.tgz" | sha256sum | cut -c1-64)
cp "$work/layer.tgz" "$o/blobs/sha256/$ls"
printf '{"architecture":"%s","os":"linux","rootfs":{"type":"layers","diff_ids":["sha256:%s"]},"config":{"Env":["PATH=/bin"]}}' \
    "$goarch" "$diff" > "$work/config"
cs=$(sha256sum < "$work/config" | cut -c1-64)
csize=$(wc -c < "$work/config")
cp "$work/config" "$o/blobs/sha256/$cs"
printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[{"mediaType":"application/vnd.oci.image.layer.v1.tar+gzip","digest":"sha256:%s","size":%s}]}' \
    "$cs" "$csize" "$ls" "$lsize" > "$work/manifest"
ms=$(sha256sum < "$work/manifest" | cut -c1-64)
msize=$(wc -c < "$work/manifest")
cp "$work/manifest" "$o/blobs/sha256/$ms"
printf '{"imageLayoutVersion":"1.0.0"}' > "$o/oci-layout"
printf '{"schemaVersion":2,"manifests":[{"mediaType":"application/vnd.oci.image.manifest.v1+json","digest":"sha256:%s","size":%s,"annotations":{"org.opencontainers.image.ref.name":"check"}}]}' \
    "$ms" "$msize" > "$o/index.json"
tar -C "$o" -cf "$work/image.tar" .

# The causes of a skip: qemu-user runs rungvx (no ptrace for systrap), or
# rungvx names a feature of the runner that refuses systrap: an AppArmor
# profile or kernel.yama.ptrace_scope 2 or 3 that denies ptrace or the
# signals (the hints of platformFailureHint of gvx). systrap needs no user
# namespace.
skip='may deny systrap signals or ptrace|may deny intra-container signals and ptrace|kernel\.yama\.ptrace_scope=[0-9]+ blocks unprivileged systrap ptrace'
emulate=$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)
mkdir -p "$work/home" "$work/cache"
run_box() { # NAME ARGS...: rungvx run --rm ARGS as the user of the check.
    b_name=$1
    shift
    b_rc=0
    if [ -n "$emulate" ]; then
        echo "check: qemu-$emulate runs rungvx on this runner: skip the sandbox ($b_name)"
        return 1
    fi
    HOME=$work/home timeout 300 "$r" run --rm -cache-dir "$work/cache" "$@" \
        > "$work/$b_name.out" 2> "$work/$b_name.err" < /dev/null || b_rc=$?
    if [ "$b_rc" = 0 ]; then
        return 0
    elif grep -Eq "$skip" "$work/$b_name.err"; then
        echo "check: the runner refuses systrap: skip the sandbox $b_name ($(grep -Eo "$skip" "$work/$b_name.err" | head -n1))"
        return 1
    fi
    cat "$work/$b_name.err" >&2
    die "rungvx run ($b_name) fails with exit $b_rc"
}
if run_box image --network none "$work/image.tar" /bin/rungvx --version; then
    l=$(head -n1 "$work/image.out")
    [ "$l" = "rungvx v$version+dirty" ] || die "rungvx in the sandbox gives '$l'"
    echo "check: rungvx as $(id -un) runs a sandbox of systrap: the guest gives '$l'"
    # Patch 478: eth0 of the guest on a Unix stream socket of a test. The
    # listener counts the bytes; the sandbox must start and end.
    sock=$work/link.sock
    python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX)
s.bind(sys.argv[1])
s.listen(1)
s.settimeout(300)
c, _ = s.accept()
n = 0
while True:
    d = c.recv(65536)
    if not d:
        break
    n += len(d)
print(n)' "$sock" > "$work/link.bytes" &
    lpid=$!
    n=0
    while [ ! -S "$sock" ]; do
        [ "$n" -lt 50 ] || die "the listener of the test makes no socket $sock"
        sleep 0.1
        n=$((n + 1))
    done
    run_box link --link-socket "$sock" "$work/image.tar" /bin/rungvx --version ||
        die "rungvx runs a sandbox with no network, but not with --link-socket"
    wait "$lpid" || die "the listener of the link socket fails"
    l=$(head -n1 "$work/link.out")
    [ "$l" = "rungvx v$version+dirty" ] || die "rungvx in the sandbox of the link gives '$l'"
    echo "check: rungvx run --link-socket runs a sandbox on a socket of the test ($(cat "$work/link.bytes") bytes)"
fi
ck_scratch "rungvx v$version+dirty" /bin/rungvx --version
ck_end
