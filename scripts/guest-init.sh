#!/bin/sh
# shellcheck disable=SC2154 # /gc/env sets HOST, NAME, RELEASE, CHECK, AS and PERS.
# The init of the guest of scripts/guest-check.sh (T-027): the file /init
# of its initramfs. It mounts the file systems of the kernel, loads the
# modules of /gc/modules, adds the user check (sudo with no password, as
# on a runner of GitHub), runs the check.sh of the tag as each user of
# AS (user, root) under the command PERS (linux32 or nothing), prints
# each log on the console with the prefix "@gc WHO: " and the marker
# "@gc-end WHO RC", then stops the guest.
PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH
# pivot_root(2) refuses a root on the rootfs of the initramfs (EINVAL;
# bwrap on Linux 6.18). Stage 1 copies the files to a tmpfs and makes it
# the root (switch_root); stage 2 runs the check.
if [ "${GC_STAGE:-1}" = 1 ]; then
    mkdir -p /mnt
    mount -t tmpfs -o mode=0755 tmpfs /mnt
    for d in /*; do
        case $d in
            /mnt | /proc | /sys | /dev | /tmp) mkdir -p "/mnt$d" ;;
            *) cp -a "$d" /mnt/ ;;
        esac
    done
    GC_STAGE=2 exec switch_root /mnt /init
fi
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev 2> /dev/null || true
mkdir -p /dev/pts /dev/shm /sys/fs/cgroup
mount -t devpts devpts /dev/pts
mount -t tmpfs -o mode=1777 tmpfs /dev/shm
mount -t tmpfs -o mode=1777 tmpfs /tmp
mount -t cgroup2 cgroup2 /sys/fs/cgroup 2> /dev/null || true
ip link set lo up 2> /dev/null || true
hostname guest
for m in /gc/modules/*.ko; do
    [ ! -f "$m" ] || insmod "$m" || echo "@gc: insmod $m fails"
done
# The mode of udev of a distribution (50-udev-default.rules): each user
# opens /dev/net/tun, as on a runner.
[ ! -c /dev/net/tun ] || chmod 0666 /dev/net/tun
# shellcheck source=/dev/null # guest-check.sh writes /gc/env.
. /gc/env
adduser -D -u 1000 check > /dev/null 2>&1 || echo "@gc: adduser fails"
echo 'check ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/check
chmod 0440 /etc/sudoers.d/check
chmod 0755 /gc /gc/run
echo "@gc: kernel $(uname -r) $(uname -m) ($PERS uname -m: $($PERS uname -m)), $(nproc) CPUs, $(sed -n 's/^MemTotal: *//p' /proc/meminfo)"
cmd="cd /gc/run && ARCH=$HOST PACKAGE=$NAME RELEASE=$RELEASE CHECK_STATIC=/gc/check-static.sh"
cmd="$cmd HOME=\$HOME PATH=$PATH $PERS sh /gc/recipe/pkgs/$NAME/$CHECK /gc/run/dist $RELEASE $HOST"
for who in $AS; do
    start=$(date +%s)
    rc=0
    if [ "$who" = root ]; then
        env -i HOME=/root sh -c "$cmd" > "/gc/$who.log" 2>&1 < /dev/null || rc=$?
    else
        su -s /bin/sh check -c "env -i HOME=/home/check sh -c '$cmd'" > "/gc/$who.log" 2>&1 < /dev/null || rc=$?
    fi
    sed "s/^/@gc $who: /" "/gc/$who.log"
    echo "@gc: $who: $(($(date +%s) - start)) s"
    echo "@gc-end $who $rc"
done
sync
reboot -f
