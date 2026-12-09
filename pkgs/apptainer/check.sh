#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of Apptainer on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/apptainer/check.sh DIST RELEASE ARCH
#
# The archive holds the tree of PREFIX: ./bin/apptainer (static), the
# link ./bin/singularity, ./bin/run-singularity (POSIX sh),
# ./libexec/apptainer/bin/starter and ./libexec/apptainer/cni/* (static),
# ./etc/apptainer/*, and the links of the helpers in
# ./libexec/apptainer/bin. apptainer reports the version of pkg.toml. It
# runs from the directory of the check (the relocation): buildcfg gives
# the paths of that directory. apptainer runs a program in a container of
# a directory (a sandbox) as the user and as root; a SIF image when
# mksquashfs is in PATH. A skip has a cause below. Each CNI plugin
# reports the version of its module, also in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_static
r=$(cd "$root" && pwd -P)
b=$r/bin
for f in bin/apptainer bin/run-singularity libexec/apptainer/bin/starter etc/apptainer/apptainer.conf \
    etc/apptainer/seccomp-profiles/default.json etc/apptainer/network/00_bridge.conflist; do
    [ -f "$r/$f" ] || die "no file ./$f"
done
[ "$(readlink "$b/singularity")" = apptainer ] || die "./bin/singularity is not a link to apptainer"
cni=$(sed -n 's|^github.com/containernetworking/plugins@\(v[0-9.]*\)\t.*|\1|p' "$dist/$name-$release-linux-$arch.linked.txt")
[ -n "$cni" ] || die "linked.txt gives no version of the CNI plugins"
for p in bridge host-local loopback ptp macvlan ipvlan firewall portmap; do
    ck_line "CNI $p plugin $cni" "$r/libexec/apptainer/cni/$p"
done
for h in squashfuse_ll squashfuse fuse2fs fuse-overlayfs gocryptfs mksquashfs unsquashfs archivemount \
    proot:proot-rootless; do
    [ "$(readlink "$r/libexec/apptainer/bin/${h%%:*}")" = "../../../bin/${h#*:}" ] ||
        die "no link libexec/apptainer/bin/${h%%:*} -> ../../../bin/${h#*:}"
done
ck_line "apptainer version $version" "$b/apptainer" --version
"$b/apptainer" buildcfg > "$work/buildcfg.txt"
for v in "LIBEXECDIR=$r/libexec" "SYSCONFDIR=$r/etc" "APPTAINER_CONFDIR=$r/etc/apptainer"; do
    grep -qx "$v" "$work/buildcfg.txt" || die "apptainer buildcfg gives no $v (the relocation)"
done
echo "check: apptainer runs from $r (buildcfg gives its paths)"

# A sandbox: a directory with a static program, /etc/passwd and
# /etc/group (Apptainer adds the user to them). apptainer exec runs
# /bin/apptainer of the sandbox, which reports its version.
sb=$work/sandbox
mkdir -p "$sb/bin" "$sb/etc" "$sb/tmp"
cp "$b/apptainer" "$sb/bin/apptainer"
echo 'root:x:0:0:root:/root:/bin/sh' > "$sb/etc/passwd"
echo 'root:x:0:' > "$sb/etc/group"
# The causes of a skip: qemu-user runs apptainer (no namespaces), the host
# refuses a user namespace (the user; AppArmor below), the capability
# set of root is smaller than the full set (a container or a VM that
# drops one), or no root and no sudo (77). The messages of Apptainer have colour codes.
skip='Failed to create user namespace: not allowed to create user namespace|Requesting capability set 0x[0-9a-f]+ while permitted capability set is 0x[0-9a-f]+'
# Ubuntu 24.04 (the runners) restricts a user namespace of a program with
# no profile of AppArmor: the kernel refuses the write to setgroups. A skip
# of that message only when the sysctl of the restriction is 1.
if [ "$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2> /dev/null || true)" = 1 ]; then
    skip="$skip|Could not write info to setgroups: Permission denied"
fi
emulate=$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)
run_exec() { # WHO ARGS...: run apptainer exec as the user or root.
    e_who=$1
    shift
    e_rc=0
    if [ -n "$emulate" ]; then
        echo "check: qemu-$emulate runs apptainer on this runner: skip exec as $e_who"
        return 0
    fi
    if [ "$e_who" = root ]; then
        ck_root "$b/apptainer" -s exec "$@" > "$work/exec.out" 2> "$work/exec.err" || e_rc=$?
    else
        "$b/apptainer" -s exec "$@" > "$work/exec.out" 2> "$work/exec.err" || e_rc=$?
    fi
    if [ "$e_rc" = 0 ]; then
        grep -qx "apptainer version $version" "$work/exec.out" || die "exec as $e_who gives '$(cat "$work/exec.out")'"
        echo "check: apptainer exec $1 as $e_who runs a program in the container"
    elif [ "$e_rc" = 77 ] || grep -Eq "$skip" "$work/exec.err"; then
        echo "check: apptainer exec as $e_who: skip ($(grep -Eo "^check: .*|$skip" "$work/exec.err" | head -n1))"
    else
        cat "$work/exec.err" >&2
        die "apptainer exec $1 as $e_who fails with exit $e_rc"
    fi
}
run_exec user "$sb" /bin/apptainer --version
run_exec root "$sb" /bin/apptainer --version
# A SIF image of the sandbox (apptainer build runs mksquashfs).
if command -v mksquashfs > /dev/null 2>&1 && [ -z "$emulate" ]; then
    APPTAINER_IGNORE_PROOT=1 "$b/apptainer" -s build "$work/t.sif" "$sb" > "$work/build.log" 2>&1 ||
        { cat "$work/build.log" >&2; die "apptainer build of a SIF image fails"; }
    "$b/apptainer" sif list "$work/t.sif" | grep -q 'Squashfs' || die "the SIF image has no squashfs partition"
    echo "check: apptainer build makes a SIF image of the sandbox"
    run_exec root "$work/t.sif" /bin/apptainer --version
else
    echo "check: no mksquashfs in PATH (or qemu-user): skip the SIF image"
fi
# apptainer needs /etc/passwd with the user, also for --version: a
# scratch container has none. A CNI plugin reports its version there.
ck_scratch "CNI bridge plugin $cni" /libexec/apptainer/cni/bridge
ck_end
