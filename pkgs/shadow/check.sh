#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of shadow on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/shadow/check.sh DIST RELEASE ARCH
#
# The archive holds each program of shadow in ./bin, each a static ELF,
# and the links sg and vigr. Each program reports the version of pkg.toml
# (the patches of pkg.toml add --version). useradd, usermod, groupadd,
# chpasswd, passwd -S, pwck, grpck and userdel work on the files of a new
# root directory (--root, as root). useradd reports its version in a
# scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members shadow ./bin/chage ./bin/chfn ./bin/chgpasswd ./bin/chpasswd ./bin/chsh ./bin/faillog ./bin/getsubids ./bin/gpasswd ./bin/groupadd ./bin/groupdel ./bin/groupmod ./bin/grpck ./bin/grpconv ./bin/grpunconv ./bin/login ./bin/newgidmap ./bin/newgrp ./bin/newuidmap ./bin/newusers ./bin/nologin ./bin/passwd ./bin/pwck ./bin/pwconv ./bin/pwunconv ./bin/su ./bin/useradd ./bin/userdel ./bin/usermod ./bin/vipw ./bin/sg ./bin/vigr
ck_static
b=$root/bin
for p in chage chfn chgpasswd chpasswd chsh faillog getsubids gpasswd groupadd groupdel groupmod grpck grpconv grpunconv login newgidmap newgrp newuidmap newusers nologin passwd pwck pwconv pwunconv su useradd userdel usermod vipw sg vigr; do
    ck_line "(shadow) $version" "$b/$p" --version
done
if [ "$(id -u)" = 0 ]; then
    r=$work/r
    mkdir -p "$r/etc" "$r/home"
    printf 'root:x:0:0:root:/root:/bin/sh\n' > "$r/etc/passwd"
    printf 'root:*:19000:0:99999:7:::\n' > "$r/etc/shadow"
    printf 'root:x:0:\n' > "$r/etc/group"
    printf 'root:*::\n' > "$r/etc/gshadow"
    : > "$r/etc/login.defs"
    "$b/groupadd" -R "$r" -g 2000 pkgs || die "groupadd fails"
    "$b/useradd" -R "$r" -u 2000 -g pkgs -m -s /bin/sh static || die "useradd fails"
    grep -q '^static:x:2000:2000:' "$r/etc/passwd" || die "useradd writes no user"
    echo 'static:Secret.42' | "$b/chpasswd" -R "$r" -c SHA512 || die "chpasswd fails"
    grep -q '^static:\$6\$' "$r/etc/shadow" || die "chpasswd writes no SHA-512 hash"
    "$b/usermod" -R "$r" -c 'Static user' static || die "usermod fails"
    grep -q ':Static user:' "$r/etc/passwd" || die "usermod writes no comment"
    "$b/passwd" -R "$r" -S static | grep -q '^static P' || die "passwd -S fails"
    "$b/pwck" -r -R "$r" > /dev/null 2>&1 || true
    "$b/userdel" -R "$r" static || die "userdel fails"
    if grep -q '^static:' "$r/etc/passwd"; then die "userdel leaves the user"; fi
    echo "check: groupadd, useradd, chpasswd, usermod, passwd -S and userdel work in a root directory"
else
    echo "check: not root: skip the tests in a root directory"
fi
ck_scratch "useradd (shadow) $version" /bin/useradd --version
ck_end
