#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of OpenDoas on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/doas/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/doas, a static ELF. doas reports the version of
# pkg.toml (the patch of pkg.toml adds --version), accepts a valid
# configuration file and refuses a bad one (-C), and gives the decision
# of a rule for a command. doas reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members doas ./bin/doas
ck_static
b=$root/bin
ck_line "doas (OpenDoas) $version" "$b/doas" --version
printf 'permit nopass root as nobody cmd /bin/true\ndeny root cmd /bin/false\n' > "$work/doas.conf"
"$b/doas" -C "$work/doas.conf" || die "doas -C does not accept a valid file"
echo 'permit bad syntax here' > "$work/bad.conf"
if "$b/doas" -C "$work/bad.conf" 2> /dev/null; then die "doas -C accepts a bad file"; fi
if [ "$(id -u)" = 0 ]; then
    [ "$("$b/doas" -C "$work/doas.conf" -u nobody /bin/true)" = 'permit nopass' ] || die "doas -C gives no permit"
    [ "$("$b/doas" -C "$work/doas.conf" /bin/false)" = deny ] || die "doas -C gives no deny"
fi
echo "check: doas -C checks a configuration file and its rules"
ck_scratch "doas (OpenDoas) $version" /bin/doas --version
ck_end
