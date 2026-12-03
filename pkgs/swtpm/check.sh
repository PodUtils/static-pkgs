#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of swtpm on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/swtpm/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/swtpm, swtpm_setup, swtpm_ioctl and swtpm_bios,
# each a static ELF. Each program reports the version of pkg.toml.
# swtpm_setup makes the state of a TPM 2.0 with an endorsement key (it
# runs swtpm), and swtpm_ioctl talks to a running swtpm. swtpm reports
# its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members swtpm ./bin/swtpm ./bin/swtpm_setup ./bin/swtpm_ioctl ./bin/swtpm_bios
ck_static
b=$root/bin
for p in swtpm swtpm_setup swtpm_ioctl; do
    ck_line "version $version" "$b/$p" --version
done
ck_line "version $version" "$b/swtpm_bios" -v
"$b/swtpm" socket --tpm2 --print-capabilities | grep -q '"type": "swtpm"' || die "swtpm --print-capabilities fails"
mkdir "$work/st" "$work/cfg"
: > "$work/cfg/swtpm_setup.conf"
XDG_CONFIG_HOME=$work/cfg "$b/swtpm_setup" --tpm2 --tpmstate "$work/st" --createek --config "$work/cfg/swtpm_setup.conf" \
    --tpm "$b/swtpm socket" > "$work/setup.txt" 2>&1 || { cat "$work/setup.txt" >&2; die "swtpm_setup fails"; }
[ -s "$work/st/tpm2-00.permall" ] || die "swtpm_setup makes no TPM state"
"$b/swtpm" socket --tpm2 --tpmstate dir="$work/st" --ctrl type=unixio,path="$work/ctrl" \
    --server type=unixio,path="$work/srv" --flags not-need-init,startup-clear --daemon --pid file="$work/pid"
n=0
until [ -S "$work/ctrl" ] || [ "$n" -ge 20 ]; do sleep 1; n=$((n + 1)); done
"$b/swtpm_ioctl" --unix "$work/ctrl" -g | grep -q '^ptm configuration flags' || die "swtpm_ioctl -g fails"
"$b/swtpm_ioctl" --unix "$work/ctrl" -s || die "swtpm_ioctl -s fails"
echo "check: swtpm_setup makes a TPM 2.0 state; swtpm_ioctl talks to swtpm"
ck_scratch "version $version" /bin/swtpm --version
ck_end
