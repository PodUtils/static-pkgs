# shellcheck disable=SC2154 # pkglib.sh sets dir and deps.
# The function of libfuse 2 for the build.sh of fuse and of the packages
# that build libfuse 2 as a [[dep]] (fuse-exfat). They source
# /scripts/pkglib.sh, then this file (/recipe/fuse2lib.sh or
# /pkgs/fuse/fuse2lib.sh).

# The configure of libfuse 2 in the directory DIR, with the other words:
# static, no examples, no udev rule and no init script in the install,
# /usr/bin/fusermount. GCC 15 uses C23 by default; libfuse 2.9.9 is
# older C: gnu17.
fuse2_configure() {
    f_dir=$1
    shift
    (cd "$f_dir" && ./configure --disable-shared --enable-static --disable-example --disable-mtab \
        MOUNT_FUSE_PATH=/usr/sbin UDEV_RULES_PATH=/usr/lib/udev/rules.d INIT_D_PATH=/etc/init.d \
        CFLAGS="-O2 -fPIC -std=gnu17" "$@") || { cd "$f_dir" && ac_fail; }
}

# The [[dep]] NAME: the tarball of libfuse 2 (its SHA-256 and its
# signature). Build the static libfuse into /work/deps/NAME: the library
# only. The helper fusermount of the package fuse does the mounts of a
# user that is not root.
dep_libfuse2() {
    dep_source "$1"
    fuse2_configure "$dir" --prefix="$deps/$1" --libdir="$deps/$1/lib" --enable-lib --disable-util
    make -C "$dir" -j"$(nproc)"
    make -C "$dir" install
    [ -f "$deps/$1/lib/libfuse.a" ] || die "no static libfuse.a"
    dep_use "$1"
}
