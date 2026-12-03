#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of sudo on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/sudo/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/sudo, visudo, sudoreplay, cvtsudoers,
# sudo_logsrvd and sudo_sendlog, each a static ELF, and the link
# sudoedit. Each program reports the version of pkg.toml. visudo checks a
# good and a bad sudoers file, and cvtsudoers writes JSON. cvtsudoers reports its version in a
# scratch container (sudo needs a passwd file).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members sudo ./bin/sudo ./bin/visudo ./bin/sudoreplay ./bin/cvtsudoers ./bin/sudo_logsrvd ./bin/sudo_sendlog ./bin/sudoedit
ck_static
b=$root/bin
# The version of upstream: 1.9.17p2 for the version 1.9.17.2 of pkg.toml.
version=${version%.*}p${version##*.}
# As root: sudo of a user asks for the owner uid 0 and the setuid bit.
ck_line "Sudo version $version" ck_root "$b/sudo" -V
ck_line "Sudo version $version" ck_root "$b/sudoedit" -V
ck_line "visudo version $version" "$b/visudo" -V
ck_line "sudoreplay version $version" "$b/sudoreplay" -V
ck_line "cvtsudoers version $version" "$b/cvtsudoers" -V
ck_line "sudo_logsrvd version $version" "$b/sudo_logsrvd" -V
ck_line "sudo_sendlog version $version" "$b/sudo_sendlog" -V
printf 'Defaults env_reset\nroot ALL=(ALL:ALL) ALL\n%%wheel ALL=(ALL) NOPASSWD: /bin/true\n' > "$work/sudoers"
"$b/visudo" -c -f "$work/sudoers" > /dev/null || die "visudo -c does not accept a good file"
echo 'root ALL=(ALL' > "$work/bad"
if "$b/visudo" -c -f "$work/bad" > /dev/null 2>&1; then die "visudo -c accepts a bad file"; fi
"$b/cvtsudoers" -f json "$work/sudoers" | grep -q '"User_Specs"' || die "cvtsudoers -f json fails"
echo "check: visudo checks sudoers files; cvtsudoers writes JSON"
ck_scratch "cvtsudoers version $version" /bin/cvtsudoers -V
ck_end
