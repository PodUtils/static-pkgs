#!/bin/sh
# shellcheck disable=SC2154,SC2046 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of OpenSSH on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/openssh/check.sh DIST RELEASE ARCH
#
# The archive holds the programs of OpenSSH in ./bin, each a static ELF.
# ssh reports the version of pkg.toml (10.6.2 is OpenSSH_10.6p2) and
# OpenSSL. ssh-keygen makes a key; sshd checks a configuration and
# accepts a login of ssh with that key on a local port; sftp copies a
# file by sftp-server. sshd reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="ssh scp sftp ssh-add ssh-agent ssh-keygen ssh-keyscan sshd sshd-session sshd-auth sftp-server ssh-keysign ssh-sk-helper"
ck_members openssh $(for p in $progs; do echo "./bin/$p"; done)
ck_static
uv=OpenSSH_${version%.*}p${version##*.}
b=$root/bin
ck_line "$uv," "$b/ssh" -V
ck_line "OpenSSL 4" "$b/ssh" -V
"$b/ssh" -Q key | grep -qx sk-ssh-ed25519@openssh.com || die "ssh has no FIDO key type"

# A server on a local port as the user of the check, with a host key and
# a user key of ssh-keygen. The helpers come from SshdSessionPath and
# SshdAuthPath. The privilege separation of sshd needs root and the user
# sshd: the test runs sshd -t when the user exists, and a login when it
# runs as root too. build.sh runs the login test in its container.
k=$work/keys
mkdir -m 700 "$k"
"$b/ssh-keygen" -q -t ed25519 -N '' -f "$k/host"
"$b/ssh-keygen" -q -t ed25519 -N '' -f "$k/user"
cp "$k/user.pub" "$k/authorized_keys"
cat > "$k/sshd_config" <<EOF
Port 22999
ListenAddress 127.0.0.1
HostKey $k/host
AuthorizedKeysFile $k/authorized_keys
PasswordAuthentication no
StrictModes no
PidFile $k/sshd.pid
SshdSessionPath $b/sshd-session
SshdAuthPath $b/sshd-auth
Subsystem sftp $b/sftp-server
EOF
if ! id sshd > /dev/null 2>&1; then
    echo "check: no user sshd: skip the test of sshd (build.sh runs it)"
elif [ "$(id -u)" != 0 ]; then
    "$b/sshd" -t -f "$k/sshd_config" || die "sshd -t rejects the configuration"
    echo "check: sshd -t accepts the configuration; not root: skip the login test"
else
    "$b/sshd" -t -f "$k/sshd_config" || die "sshd -t rejects the configuration"
    "$b/sshd" -f "$k/sshd_config" -E "$k/sshd.log"
    n=0
    until [ -s "$k/sshd.pid" ] || [ "$n" -ge 50 ]; do n=$((n + 1)); sleep 0.1; done
    set -- -F /dev/null -i "$k/user" -p 22999 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o BatchMode=yes
    got=$("$b/ssh" "$@" root@127.0.0.1 echo ok 2> "$k/ssh.err") || true
    echo hello > "$work/f"
    "$b/sftp" -S "$b/ssh" -P 22999 -i "$k/user" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -b - root@127.0.0.1 > /dev/null 2>> "$k/ssh.err" <<EOF || true
put $work/f $work/g
EOF
    kill "$(cat "$k/sshd.pid")"
    [ "$got" = ok ] || { cat "$k/ssh.err" "$k/sshd.log" >&2; die "ssh does not log in to sshd"; }
    cmp -s "$work/f" "$work/g" || { cat "$k/ssh.err" "$k/sshd.log" >&2; die "sftp does not copy a file"; }
    echo "check: ssh logs in to sshd with an ed25519 key; sftp copies a file"
fi
# ssh needs a user in /etc/passwd; sshd -V runs with none.
ck_scratch "$uv," /bin/sshd -V
ck_end
