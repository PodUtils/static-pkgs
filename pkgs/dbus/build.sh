#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static D-Bus in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the tarball of dbus and its signature, the patch, and
# the tarball of expat and its signature. /out/dist:
#   dbus-RELEASE-linux-ARCH.tar.gz      ./bin/PROGRAM for each program,
#                                       ./share/dbus-1/session.conf and
#                                       system.conf
#   dbus-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   dbus-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

progs="dbus-daemon dbus-send dbus-monitor dbus-launch dbus-run-session dbus-uuidgen
dbus-cleanup-sockets dbus-test-tool dbus-update-activation-environment"
start meson samurai
pkg_source

# The patches of pkg.toml (PKG_PATCHES), in order; each is a source asset.
for p in $(echo "${PKG_PATCHES:-}" | tr , ' '); do
    (cd "$tree" && git apply --whitespace=nowarn "/recipe/$p") || die "the patch $p does not apply"
    cp "/recipe/$p" "/out/source/$(basename "$p")"
    say "the patch $(basename "$p") applies"
done

export PKG_CONFIG="pkgconf --static"
dep_expat

# dbus: the static libdbus and each program, with epoll and inotify. No
# systemd, X11, SELinux, AppArmor, libaudit, documents or tests. The
# paths of a distribution: /etc, /usr/share/dbus-1, /var, /run. GNU ld
# writes the map of each link to /work/maps/PROGRAM.map.
meson setup /work/build "$tree" --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
    --buildtype=release --default-library=static --wrap-mode=nodownload -Druntime_dir=/run \
    -Dsystemd=disabled -Dx11_autolaunch=disabled -Dselinux=disabled -Dapparmor=disabled \
    -Dlibaudit=disabled -Ddoxygen_docs=disabled -Dxml_docs=disabled -Dducktype_docs=disabled \
    -Dqt_help=disabled -Dmodular_tests=disabled -Dinstalled_tests=false -Dvalgrind=disabled \
    -Dlaunchd=disabled -Dkqueue=disabled -Drelocation=disabled -Depoll=enabled -Dinotify=enabled \
    -Dmessage_bus=true -Dtools=true -Dc_link_args="-static -Wl,-Map=/work/maps/"
meson compile -C /work/build
meson install -C /work/build --destdir /work/dst
for p in $progs; do
    f=$(find /work/dst -type f -name "$p" | head -n1)
    [ -n "$f" ] || die "no program $p"
    install -m 0755 "$f" "/work/stage/bin/$p"
done
mkdir -p /work/stage/share/dbus-1
for c in session.conf system.conf; do
    install -m 0644 "/work/dst/usr/share/dbus-1/$c" "/work/stage/share/dbus-1/$c"
done
stage_check
b=/work/stage/bin
for p in $progs; do
    line=$("$b/$p" --version 2>&1 | head -n1)
    case $line in *" $PKG_VERSION"*) ;; *) die "$p --version gives '$line'" ;; esac
done
# A session bus: dbus-run-session starts dbus-daemon, and dbus-send asks
# the bus for its names.
$b/dbus-run-session --config-file=/work/stage/share/dbus-1/session.conf --dbus-daemon=$b/dbus-daemon -- \
    $b/dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.ListNames > /work/names.txt
grep -q '"org.freedesktop.DBus"' /work/names.txt || die "dbus-send gets no names of the session bus"
pack dbus /work/stage
linked dep:expat
finish
