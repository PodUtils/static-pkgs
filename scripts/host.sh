# The check of the host of a build in the container. A build script
# sources it (`. /scripts/host.sh`) and runs host_check. PKG_UNAME_M
# (scripts/pkg.py env) gives the names that `uname -m` may give on the host
# PKG_ARCH; host_check stops the build on another machine.
host_check() {
    : "${PKG_ARCH:?}" "${PKG_UNAME_M:?}"
    host_m=$(uname -m)
    for host_u in $(echo "$PKG_UNAME_M" | tr , ' '); do
        [ "$host_m" = "$host_u" ] && return 0
    done
    echo "host: the container runs on $host_m, not on $PKG_ARCH ($PKG_UNAME_M)" >&2
    exit 1
}
