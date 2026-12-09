# The cross compiler of a host of build.cross (pkg.toml). build.sh
# sources this file and runs cross_setup in the container of amd64.
#
# cross_setup installs clang and the binutils of the host, and puts the
# packages of the host (musl-dev, libstdc++-dev, gcc, linux-headers) into
# the sysroot /sysroot, from the same repositories and with the keys of
# the host in /usr/share/apk/keys/APKARCH. It writes the compilers
# /work/cross/cc and /work/cross/c++ (clang for the host, with the
# sysroot, the runtime of GCC of the sysroot and GNU ld of the host), and
# sets CROSS_DEST_CPU (--dest-cpu of configure), CROSS_ARGS (more
# arguments of configure), CROSS_TRIPLE, CROSS_APK
# (the arch of apk), CC, CXX, AR, STRIP. The build of Node.js is then the
# build of a native host: each program of the build (torque, mksnapshot,
# node_mksnapshot, the tools of ICU) is of the host, and runs with the
# qemu-user of binfmt_misc (scripts/binfmt.sh, the flag F).
#
# Reproduce: `apk add --root /sysroot --arch riscv64 --initdb --keys-dir
# /usr/share/apk/keys/riscv64 --no-scripts musl-dev libstdc++-dev gcc`,
# then `clang++ --target=riscv64-alpine-linux-musl --sysroot=/sysroot
# --gcc-install-dir=/sysroot/usr/lib/gcc/riscv64-alpine-linux-musl/15.2.0
# --ld-path=/usr/bin/riscv64-alpine-linux-musl-ld -static-pie` gives a
# static-pie of riscv64 that runs under qemu-riscv64.

# shellcheck disable=SC2034 # build.sh reads CROSS_DEST_CPU, CROSS_ARGS and STRIP.
CROSS_SYSROOT=/sysroot

# cross_cpu ARCH: the CPU of qemu-user (QEMU_CPU) for the programs of the
# host ARCH in the build and in check.sh, else nothing (the default CPU
# of qemu-user). armv6: arm1176 (ARMv6 with VFPv2 and no NEON, as the
# CPU of a Raspberry Pi 1 or Zero); the default CPU of qemu-arm has NEON,
# and hides an instruction of ARMv7 and the absence of SIMD.
cross_cpu() {
    case $1 in
        armv6) echo arm1176 ;;
    esac
}

cross_setup() {
    flags='' CROSS_ARGS=''
    case $PKG_ARCH in
        armv7) CROSS_APK=armv7 CROSS_DEST_CPU=arm ;;
        # The CPU of armhf of Alpine (ARMv6KZ with VFPv2): clang takes
        # ARMv6 with no LDREXD for armv6-alpine-linux-musleabihf.
        armv6) CROSS_APK=armhf CROSS_DEST_CPU=arm flags=-mcpu=arm1176jzf-s ;;
        riscv64) CROSS_APK=riscv64 CROSS_DEST_CPU=riscv64 ;;
        ppc64le) CROSS_APK=ppc64le CROSS_DEST_CPU=ppc64 ;;
        # tools/v8_gypfiles/toolchain.gypi takes the byte order of python
        # (of amd64: little) for v8_host_byteorder, and then defines
        # V8_TARGET_ARCH_S390_LE_SIM (the simulator of s390x on a
        # little-endian host). s390x is big-endian.
        s390x) CROSS_APK=s390x CROSS_DEST_CPU=s390x CROSS_ARGS=-Dv8_host_byteorder=big ;;
        # deps/openssl of Node.js has no assembly for loongarch64
        # (config/archs/linux64-loongarch64 has no-asm only):
        # openssl_asm.gypi takes the files of x64, and clang stops at
        # crypto/bn/asm/x86_64-gcc.c ("invalid output constraint '=a'").
        loongarch64) CROSS_APK=loongarch64 CROSS_DEST_CPU=loong64 CROSS_ARGS=--openssl-no-asm ;;
        *) die "no cross compiler for $PKG_ARCH" ;;
    esac
    [ -d "/usr/share/apk/keys/$CROSS_APK" ] || die "no keys of apk for $CROSS_APK"
    retry apk add clang22 "binutils-$CROSS_APK"
    retry apk add --root "$CROSS_SYSROOT" --arch "$CROSS_APK" --initdb --no-scripts \
        --keys-dir "/usr/share/apk/keys/$CROSS_APK" --repositories-file /etc/apk/repositories \
        musl-dev libstdc++-dev gcc linux-headers rust
    # The one GCC of the sysroot with the triple of Alpine.
    gdir=$(find "$CROSS_SYSROOT/usr/lib/gcc" -mindepth 2 -maxdepth 2 -type d -path '*-alpine-linux-*/*')
    if [ -z "$gdir" ] || [ "$(echo "$gdir" | wc -l)" != 1 ]; then
        die "not one GCC in $CROSS_SYSROOT: $gdir"
    fi
    CROSS_TRIPLE=$(basename "$(dirname "$gdir")")
    for t in ld ar strip; do
        [ -x "/usr/bin/$CROSS_TRIPLE-$t" ] || die "no /usr/bin/$CROSS_TRIPLE-$t"
    done
    mkdir -p /work/cross
    for c in cc:clang c++:clang++; do
        cat > "/work/cross/${c%%:*}" << EOF
#!/bin/sh
exec ${c#*:} --target=$CROSS_TRIPLE --sysroot=$CROSS_SYSROOT --gcc-install-dir=$gdir \
    --ld-path=/usr/bin/$CROSS_TRIPLE-ld -Wno-unused-command-line-argument $flags "\$@"
EOF
        chmod 0755 "/work/cross/${c%%:*}"
    done
    CC=/work/cross/cc CXX=/work/cross/c++ AR=/usr/bin/$CROSS_TRIPLE-ar STRIP=/usr/bin/$CROSS_TRIPLE-strip
    export CC CXX AR
    QEMU_CPU=$(cross_cpu "$PKG_ARCH")
    if [ -n "$QEMU_CPU" ]; then export QEMU_CPU; else unset QEMU_CPU; fi
    # The compilers give a program of the host, and qemu-user runs it.
    printf '#include <stdio.h>\nint main(void) { puts("cross"); return 0; }\n' > /work/cross/t.c
    "$CC" -static-pie -o /work/cross/t /work/cross/t.c
    [ "$(/work/cross/t)" = cross ] || die "a program of $CROSS_TRIPLE does not run: qemu-user is not in binfmt_misc"
    cross_rust
    say "cross: $CROSS_TRIPLE, the sysroot of $CROSS_APK, $(clang --version | head -1), $(rustc --version)"
}

# The Rust of the Temporal API (deps/crates). rustc of Alpine has the
# targets TRIPLE-alpine-linux-* of each arch of Alpine, and the package
# rust of the sysroot has the std of the host. /work/rustsys is a sysroot
# of rustc with the std of amd64 (for the build scripts and the proc
# macros) and of the host. RUSTFLAGS goes to the units of --target only.
# rustc reads an rlib of the same release only: the two packages rust
# must have the same version. Reproduce: rustc --print target-list | grep
# alpine.
cross_rust() {
    native=$(apk list --installed rust | sed -n 's/^\(rust-[^ ]*\) .*/\1/p')
    host=$(apk --root "$CROSS_SYSROOT" list --installed rust | sed -n 's/^\(rust-[^ ]*\) .*/\1/p')
    if [ -z "$native" ] || [ "$native" != "$host" ]; then
        die "rust of amd64 ($native) is not rust of the sysroot ($host)"
    fi
    rustc --print target-list | grep -qx "$CROSS_TRIPLE" || die "rustc has no target $CROSS_TRIPLE"
    mkdir -p /work/rustsys/lib/rustlib
    ln -s "/usr/lib/rustlib/$(rustc -vV | sed -n 's/^host: //p')" /work/rustsys/lib/rustlib/
    ln -s "$CROSS_SYSROOT/usr/lib/rustlib/$CROSS_TRIPLE" /work/rustsys/lib/rustlib/
    RUSTFLAGS=--sysroot=/work/rustsys
    export RUSTFLAGS
    # A staticlib of Rust for the host, linked into a C program by CC.
    printf '#[no_mangle]\npub extern "C" fn rust_value() -> i32 { 42 }\n' > /work/cross/r.rs
    rustc --edition 2021 -O --crate-type staticlib --target "$CROSS_TRIPLE" "$RUSTFLAGS" -o /work/cross/libr.a /work/cross/r.rs
    printf 'int rust_value(void);\nint main(void) { return rust_value() == 42 ? 0 : 1; }\n' > /work/cross/r.c
    "$CC" -static-pie -o /work/cross/r /work/cross/r.c /work/cross/libr.a
    /work/cross/r || die "a staticlib of Rust for $CROSS_TRIPLE does not run"
}
