#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of sshpass on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/sshpass/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/sshpass, a static ELF. sshpass -V reports the
# version of pkg.toml. sshpass gives the password to a program that asks
# for it on its terminal, and stops with exit 5 when the program asks
# again (a wrong password). sshpass reports its version in a scratch
# container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members sshpass ./bin/sshpass
ck_static
b=$root/bin
ck_line "sshpass $version" "$b/sshpass" -V
ask='printf "Password: " > /dev/tty; read -r p < /dev/tty; echo "got $p"'
[ "$("$b/sshpass" -p pw1 sh -c "$ask")" = "got pw1" ] || die "sshpass -p fails"
printf 'pw2\n' > "$work/pw"
[ "$("$b/sshpass" -f "$work/pw" sh -c "$ask")" = "got pw2" ] || die "sshpass -f fails"
[ "$(SSHPASS=pw3 "$b/sshpass" -e sh -c "$ask")" = "got pw3" ] || die "sshpass -e fails"
rc=0
"$b/sshpass" -p bad sh -c "$ask; $ask" > /dev/null || rc=$?
[ "$rc" = 5 ] || die "sshpass gives the exit $rc for a wrong password, not 5"
echo "check: sshpass gives the password (-p, -f, -e) and finds a wrong password"
ck_scratch "sshpass $version" /bin/sshpass -V
ck_end
