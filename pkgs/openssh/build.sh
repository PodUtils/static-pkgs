#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static OpenSSH in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of OpenSSH and its signature, and the
# source of each [[dep]] (zlib, OpenSSL, ncurses, libedit, libcbor,
# libudev-zero, libfido2). /out/dist:
#   openssh-RELEASE-linux-ARCH.tar.gz   ./bin/PROGRAM for each program
#   openssh-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   openssh-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

start perl cmake samurai autoconf automake
pkg_source
uv=$(sed -n 's/^#define SSH_PORTABLE[ \t]*"\(.*\)"$/\1/p' "$tree/version.h")
[ "$PKG_VERSION" = "$(sed -n 's/^#define SSH_VERSION[ \t]*"OpenSSH_\(.*\)"$/\1/p' "$tree/version.h").$(echo "$uv" | tr -d p)" ] ||
    die "version.h of the tarball is not the version $PKG_VERSION"

# The static link reads the private libraries of each pkg-config file.
export PKG_CONFIG="pkgconf --static"
dep_zlib
dep_openssl
dep_ncurses
dep_ac libedit CFLAGS="-O2 -fPIC"
dep_cmake libcbor -DWITH_EXAMPLES=OFF -DWITH_TESTS=OFF
dep_source libudev-zero
make -C "$dir" -j"$(nproc)" install-static PREFIX="$deps/libudev-zero" CFLAGS="-O2 -fPIC"
dep_use libudev-zero
dep_cmake libfido2 -DBUILD_EXAMPLES=OFF -DBUILD_TOOLS=OFF -DBUILD_MANPAGES=OFF \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DUSE_PCSC=OFF -DFUZZ=OFF
[ -f "$deps/libfido2/lib/libfido2.a" ] || die "no static libfido2.a"
# libfido2.pc does not name the libraries of the static link.
echo "Requires.private: libcbor libudev zlib" >> "$deps/libfido2/lib/pkgconfig/libfido2.pc"

# OpenSSH: the paths of a usual Linux host. libfido2.a has its own
# freezero, recallocarray and timingsafe_bcmp, with no header: OpenSSH
# takes those of its openbsd-compat. sshd starts sshd-session and
# sshd-auth of /usr/libexec (SshdSessionPath and SshdAuthPath of
# sshd_config change them). GNU ld writes the map of each program to
# /work/maps/PROGRAM.map.
cd "$tree"
./configure --prefix=/usr --sysconfdir=/etc/ssh --libexecdir=/usr/libexec \
    --with-privsep-path=/var/empty --with-privsep-user=sshd --with-pid-dir=/run \
    --with-ssl-dir="$deps/openssl" --with-zlib="$deps/zlib" --with-libedit="$deps/libedit" \
    --with-security-key-builtin --disable-pkcs11 --without-pam --without-selinux --without-kerberos5 \
    --disable-strip --with-ldflags="-static -Wl,-Map=/work/maps/" \
    LIBS="$(pkgconf --static --libs libfido2 libedit openssl zlib)" \
    ac_cv_func_freezero=no ac_cv_func_recallocarray=no ac_cv_func_timingsafe_bcmp=no || ac_fail
# GCC of ppc64le accepts -fzero-call-used-regs=used in the test of
# configure, but stops at cipher.c ("sorry, unimplemented: argument
# 'used' is not supported"). Reproduce: build in the Alpine image of
# linux/ppc64le.
[ "$PKG_ARCH" != ppc64le ] || sed -i 's/ -fzero-call-used-regs=used//g' Makefile
make -j"$(nproc)"
make DESTDIR=/work/dst install-nokeys
cd /

# ssh-pkcs11-helper is a stub with no PKCS#11 (--disable-pkcs11).
for f in /work/dst/usr/bin/* /work/dst/usr/sbin/* /work/dst/usr/libexec/*; do
    [ "${f##*/}" = ssh-pkcs11-helper ] || cp "$f" /work/stage/bin/
done
ls /work/stage/bin
stage_check
for p in ssh scp sftp ssh-add ssh-agent ssh-keygen ssh-keyscan sshd sshd-session sshd-auth \
    sftp-server ssh-keysign ssh-sk-helper; do
    [ -x "/work/stage/bin/$p" ] || die "no program $p"
done
line=$(/work/stage/bin/ssh -V 2>&1)
case $line in "OpenSSH_${PKG_VERSION%.*}p${PKG_VERSION##*.},"*"OpenSSL 4"*) ;; *) die "ssh -V gives '$line'" ;; esac
say "$line"
b=/work/stage/bin
/work/stage/bin/ssh -Q key | grep -qx sk-ssh-ed25519@openssh.com || die "ssh has no FIDO key type"
/work/stage/bin/ssh-keygen -q -t ed25519 -N '' -f /work/k
/work/stage/bin/ssh-keygen -l -f /work/k.pub | grep -q 'ED25519' || die "ssh-keygen makes no ed25519 key"
# A login of ssh to sshd on a local port with an ed25519 key, and a copy
# of sftp, as root in the container.
id sshd > /dev/null 2>&1 || adduser -S -D -H -h /var/empty -s /sbin/nologin sshd
mkdir -p /var/empty /root
h=/work/sshtest
mkdir -m 700 "$h"
$b/ssh-keygen -q -t ed25519 -N '' -f "$h/host"
$b/ssh-keygen -q -t ed25519 -N '' -f "$h/user"
cp "$h/user.pub" "$h/authorized_keys"
printf '%s\n' "Port 22999" "ListenAddress 127.0.0.1" "HostKey $h/host" "AuthorizedKeysFile $h/authorized_keys" \
    "PasswordAuthentication no" "StrictModes no" "PidFile $h/sshd.pid" "SshdSessionPath $b/sshd-session" \
    "SshdAuthPath $b/sshd-auth" "Subsystem sftp $b/sftp-server" > "$h/sshd_config"
$b/sshd -t -f "$h/sshd_config"
$b/sshd -f "$h/sshd_config" -E "$h/sshd.log"
n=0
until [ -s "$h/sshd.pid" ] || [ "$n" -ge 50 ]; do n=$((n + 1)); sleep 0.1; done
set -- -F /dev/null -i "$h/user" -p 22999 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o BatchMode=yes
got=$($b/ssh "$@" root@127.0.0.1 echo ok 2> "$h/ssh.err") || true
echo hello > "$h/f"
echo "put $h/f $h/g" | $b/sftp -S $b/ssh -P 22999 -i "$h/user" -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null -b - root@127.0.0.1 > /dev/null 2>> "$h/ssh.err" || true
kill "$(cat "$h/sshd.pid")"
# qemu-user has no seccomp: the sandbox of sshd-auth stops there, not on
# a Linux kernel. Then the login test is skipped.
if [ "$got" != ok ] && grep -q 'prctl(PR_SET_SECCOMP): Invalid argument' "$h/sshd.log"; then
    say "no seccomp (qemu-user): skip the login test"
else
    [ "$got" = ok ] || { cat "$h/ssh.err" "$h/sshd.log" >&2; die "ssh does not log in to sshd"; }
    cmp -s "$h/f" "$h/g" || { cat "$h/ssh.err" "$h/sshd.log" >&2; die "sftp does not copy a file"; }
    say "ssh logs in to sshd with an ed25519 key; sftp copies a file by sftp-server"
fi
pack openssh /work/stage
linked dep:zlib dep:openssl dep:libedit dep:ncurses dep:libcbor dep:libudev-zero dep:libfido2
finish
