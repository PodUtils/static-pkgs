#!/bin/sh
# Build the fully static Node.js in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* values of scripts/pkg.py env,
# PKG_OUT_OWNER (UID:GID of the files of /out). A host of build.cross
# (PKG_CROSS=1) builds in the container of amd64 with the cross compiler
# of cross.sh; qemu-user in binfmt_misc runs the programs of the host.
# Out: /out/dist (the assets of this host) and /out/source (the source,
# the same bytes on each host):
#   node-vVERSION.tar.xz                the release tarball of upstream
#   SHASUMS256.txt, SHASUMS256.txt.sig  its SHA-256 and the signature
# and in /out/dist:
#   node-RELEASE-linux-ARCH.tar.gz      ./bin/node
#   node-RELEASE-linux-ARCH.features.txt  the V8 version, and SIMD,
#                                       memory64 and JSPI of WebAssembly
#   node-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   node-RELEASE-linux-ARCH.components.txt  each package of Alpine (of
#                                       the container and of the sysroot)
set -eu

say() { echo "node: $*"; }
die() { echo "node: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}" "${PKG_SOURCE_SUMS:?}"
: "${PKG_SOURCE_SIGNATURE:?}" "${PKG_SOURCE_SIGNER:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The build of Node.js (BUILDING.md of the source: python3, a C++20
# compiler, make), and the tools of this script. Node.js builds its
# dependencies from deps/ of the tarball; no library of Alpine but musl
# and the runtime of GCC is in the link.
retry apk add python3 g++ make linux-headers
retry apk add binutils curl diffutils file git gpg gpgv gzip tar xz
# The Temporal API of V8: cargo builds the crates of deps/crates
# (temporal_rs, temporal_capi, the crates of ICU4X) offline from
# deps/crates/vendor into the static library node_crates.
retry apk add rust cargo
sysroot=
dest=
if [ -n "${PKG_CROSS:-}" ]; then
    # shellcheck source=/dev/null # cross.sh, at /recipe in the container.
    . /recipe/cross.sh
    cross_setup
    sysroot=$CROSS_SYSROOT
    # configure takes the arch of the host from the macros of CC.
    dest="--dest-cpu=$CROSS_DEST_CPU --no-cross-compiling $CROSS_ARGS"
fi

src=/work/src
name=$(basename "$PKG_SOURCE_TARBALL")
tree=$src/${name%.tar.xz}
sums=$(basename "$PKG_SOURCE_SUMS")
sig=$(basename "$PKG_SOURCE_SIGNATURE")
mkdir -p "$src" /work/maps /out/dist /out/source

# The signature of SHASUMS256.txt by the signer, the SHA-256 of the
# tarball in it, and the SHA-256 of pkg.toml.
retry curl -qfsSL --max-time 900 -o "/out/source/$name" "$PKG_SOURCE_TARBALL"
retry curl -qfsSL --max-time 60 -o "/out/source/$sums" "$PKG_SOURCE_SUMS"
retry curl -qfsSL --max-time 60 -o "/out/source/$sig" "$PKG_SOURCE_SIGNATURE"
gpg --dearmor < "/recipe/keys/$PKG_SOURCE_SIGNER.asc" > /work/signer.gpg
gpgv --status-fd 1 --keyring /work/signer.gpg "/out/source/$sig" "/out/source/$sums" > /work/gpgv.status ||
    die "the signature of $sums does not verify"
grep -q "^\[GNUPG:\] VALIDSIG $PKG_SOURCE_SIGNER " /work/gpgv.status ||
    die "the signature of $sums is not by $PKG_SOURCE_SIGNER"
grep -qx "$PKG_SOURCE_TARBALL_SHA256  $name" "/out/source/$sums" ||
    die "$sums does not give the SHA-256 $PKG_SOURCE_TARBALL_SHA256 of $name"
(cd /out/source && echo "$PKG_SOURCE_TARBALL_SHA256  $name" | sha256sum -c - > /dev/null) ||
    die "$name has another SHA-256 than $PKG_SOURCE_TARBALL_SHA256"
say "$name: SHA-256 in $sums, signature of $PKG_SOURCE_SIGNER pass"
tar -xJf "/out/source/$name" -C "$src"
[ -d "$tree" ] || die "$name has no ${name%.tar.xz}/"

# The tag is the commit, and each file of the commit that is in the
# tarball has the same bytes. The tarball of upstream leaves out some
# files of the commit (tests, tools of the repository). One file differs:
# `make tar` of upstream removes fileset.gitTracked from tools/nix/v8.nix
# (a tarball has no git). The build does not read it.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
mkdir -p /work/tree
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
rc=0
diff -rq --no-dereference /work/tree "$tree" > /work/tree.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of the commit and the tarball failed with exit $rc"
if grep -v -e '^Only in ' -e "^Files /work/tree/tools/nix/v8.nix and $tree/tools/nix/v8.nix differ\$" /work/tree.diff; then
    die "the tarball and the commit $PKG_SOURCE_COMMIT differ (above)"
fi
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it in $name has the same bytes ($(grep -c "^Only in /work/tree" /work/tree.diff || true) files only in the commit)"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree

# i686: the assembly of OpenSSL for linux-elf in deps/openssl/config
# has the lines "%ifdef __CET__" and "%endif" (the syntax of NASM), and
# GNU as stops at them ("junk at end of line, first unrecognized character
# is `%'" in aes-586.S). The C preprocessor reads each .S file: give it
# "#ifdef __CET__" and "#endif". Reproduce: grep -rn '%ifdef __CET__'
# deps/openssl/config/archs/linux-elf of the tarball.
if [ "$PKG_ARCH" = i686 ]; then
    find "$tree/deps/openssl/config/archs/linux-elf" -name '*.S' -exec \
        sed -i -e 's/^\([[:space:]]*\)%ifdef __CET__$/\1#ifdef __CET__/' -e 's/^\([[:space:]]*\)%endif$/\1#endif/' {} +
    ! grep -rqE '^[[:space:]]*%(ifdef|endif)' "$tree/deps/openssl/config/archs/linux-elf" ||
        die "linux-elf of OpenSSL still has a line of NASM"
fi
# i686: src/strings/string-hasher.cc of V8 calls _mm_cvtsi128_si64 (of
# x86_64 only) when __SSE2__ is defined, and GCC of i686 defines it:
# "error: '_mm_cvtsi128_si64' was not declared in this scope". Take the
# SSE2 path on x86_64 only; i686 takes the portable C++ path of the file.
# Reproduce: grep -n __SSE2__ deps/v8/src/strings/string-hasher.cc.
if [ "$PKG_ARCH" = i686 ]; then
    f=$tree/deps/v8/src/strings/string-hasher.cc
    sed -i 's/^#ifdef __SSE2__$/#if defined(__SSE2__) \&\& defined(__x86_64__)/' "$f"
    [ "$(grep -c '^#if defined(__SSE2__) && defined(__x86_64__)$' "$f")" = 2 ] ||
        die "string-hasher.cc has not two SSE2 paths"
fi

# armv7, armv6: the headers of deps/openssl/config select the
# configuration by the macros of the compiler, and test __ILP32__ (x32)
# before __arm__. clang defines __ILP32__ on each 32-bit target: "fatal
# error: './archs/linux-x32/asm/include/openssl/crypto.h' file not found"
# (crypto_asm.h). x32 also defines __x86_64__: test both. Reproduce:
# grep -n __ILP32__ deps/openssl/config/crypto_asm.h, and
# clang --target=armv7-alpine-linux-musleabihf -dM -E - < /dev/null.
case $PKG_ARCH in
    armv7 | armv6)
        sed -i 's/defined(__ILP32__)/defined(__ILP32__) \&\& defined(__x86_64__)/' "$tree"/deps/openssl/config/*.h
        ! grep -h 'defined(__ILP32__)' "$tree"/deps/openssl/config/*.h | grep -v '__x86_64__' ||
            die "a header of deps/openssl/config tests __ILP32__ alone"
        ;;
esac
# armv6: YIELD_PROCESSOR of V8 is the instruction isb for each ARM from
# ARMv6, but isb is of ARMv7: "error: instruction requires: data-barriers"
# (builtins-sharedarraybuffer.cc). Give it to ARMv7 and later only; armv6
# takes the fallback of the file, no instruction. Reproduce: grep -n
# '__ARM_ARCH >= 6' deps/v8/src/base/platform/yield-processor.h.
if [ "$PKG_ARCH" = armv6 ]; then
    f=$tree/deps/v8/src/base/platform/yield-processor.h
    sed -i 's/__ARM_ARCH >= 6)/__ARM_ARCH >= 7)/' "$f"
    [ "$(grep -c '__ARM_ARCH >= 7)' "$f")" = 2 ] || die "yield-processor.h has not two tests of __ARM_ARCH"
fi
# s390x: DirectMmap of abseil (in V8) puts the six arguments of mmap in
# memory and calls syscall(SYS_mmap, buf), as for glibc. syscall() of
# musl already puts the arguments of SYS_mmap in memory on s390x
# (arch/s390x/syscall_arch.h), so the kernel gets a pointer to a pointer
# and gives EINVAL: mksnapshot stops with "[low_level_alloc.cc : 599]
# RAW: mmap error: 22" (dry run 48057631117). Call mmap() of musl.
# Reproduce: a static s390x program of musl that calls
# syscall(SYS_mmap, buf) gets EINVAL.
if [ "$PKG_ARCH" = s390x ]; then
    f=$tree/deps/v8/third_party/abseil-cpp/absl/base/internal/direct_mmap.h
    sed -i 's/return reinterpret_cast<void\*>(syscall(SYS_mmap, buf));/(void)buf; return mmap(start, length, prot, flags, fd, offset);/' "$f"
    ! grep -q 'syscall(SYS_mmap, buf)' "$f" || die "direct_mmap.h still calls syscall(SYS_mmap, buf)"
fi

# --fully-static: -static for each link. GNU ld writes the map of each
# link to /work/maps/OUTPUT.map; the one of node gives linked.txt.
cd "$tree"
# shellcheck disable=SC2086 # dest is a list of words.
LDFLAGS=-Wl,-Map=/work/maps/ ./configure --fully-static --v8-enable-temporal-support $dest
# armv6: configure gives arm_version "default" for an ARM that is not
# ARMv7, and tools/v8_gypfiles/toolchain.gypi then defines
# CAN_USE_ARMV7_INSTRUCTIONS with no CAN_USE_VFP3_INSTRUCTIONS:
# src/codegen/arm/assembler-arm.cc of V8 stops with "#error
# CAN_USE_ARMV7_INSTRUCTIONS should match CAN_USE_VFP3_INSTRUCTIONS".
# arm_version 6 defines neither: V8 takes its baseline, ARMv6 with VFPv2.
# make runs gyp again for the changed config.gypi (JSON: configure.py
# writes it with json.dumps).
if [ "$PKG_ARCH" = armv6 ]; then
    sed -i 's/"arm_version": "default"/"arm_version": "6"/' config.gypi
    grep -q '"arm_version": "6"' config.gypi || {
        grep arm_ config.gypi >&2
        die "config.gypi has no arm_version 6"
    }
fi
# s390x: configure takes icu_endianness from the byte order of python (of
# amd64: "l"), and icupkg then gives node the ICU data of little-endian:
# Intl stops with "FATAL ERROR: DateTimePatternGeneratorCache::
# CreateGenerator Allocation failed" (dry run 48119089452). "b": icupkg
# swaps the data to big-endian (tools/icu/icu-generic.gyp).
if [ "$PKG_ARCH" = s390x ]; then
    sed -i 's/"icu_endianness": "l"/"icu_endianness": "b"/' config.gypi
    grep -q '"icu_endianness": "b"' config.gypi || die "config.gypi has no icu_endianness b"
fi
# s390x: make runs gyp again for a changed config.gypi with no -D of
# configure: config.gypi also gets v8_host_byteorder "big" (cross.sh),
# and node_byteorder "big" (process.config).
if [ "$PKG_ARCH" = s390x ]; then
    sed -i 's/"node_byteorder": "little"/"node_byteorder": "big", "v8_host_byteorder": "big"/' config.gypi
    grep -q '"v8_host_byteorder": "big"' config.gypi || die "config.gypi has no v8_host_byteorder big"
fi
# A host of build.cross: cargo builds node_crates for the target of
# Alpine of the host (cross.sh), and gyp takes the static library from
# out/Release/obj/gen/TRIPLE/release/ (deps/crates/crates.gyp).
if [ -n "$sysroot" ]; then
    sed -i "s/\"cargo_rust_target\": \"\"/\"cargo_rust_target\": \"$CROSS_TRIPLE\"/" config.gypi
    grep -q "\"cargo_rust_target\": \"$CROSS_TRIPLE\"" config.gypi || die "config.gypi has no cargo_rust_target $CROSS_TRIPLE"
fi
grep -q '"v8_enable_temporal_support": 1' config.gypi || die "configure gives no Temporal"
LDFLAGS=-Wl,-Map=/work/maps/ make -j"$(nproc)"
# s390x: the makefiles of gyp (out/) must not define the simulator.
if [ "$PKG_ARCH" = s390x ]; then
    grep -rqs V8_TARGET_ARCH_S390X out || die "the makefiles of out/ do not define V8_TARGET_ARCH_S390X"
    ! grep -rqs V8_TARGET_ARCH_S390_LE_SIM out || die "the build of s390x defines V8_TARGET_ARCH_S390_LE_SIM"
fi
bin=$tree/out/Release/node
[ -x "$bin" ] || die "no out/Release/node"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
mkdir -p "$stage/bin"
cp "$bin" "$stage/bin/node"
chmod 0755 "$stage/bin/node"
"${STRIP:-strip}" "$stage/bin/node"
readelf -lW "$stage/bin/node" | grep -q 'Requesting program interpreter' && die "node asks for a program interpreter"
readelf -dW "$stage/bin/node" | grep -q '(NEEDED)' && die "node has a NEEDED entry"
file "$stage/bin/node"
[ "$("$stage/bin/node" --version)" = "v$PKG_VERSION" ] || die "node does not report v$PKG_VERSION"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/node-$suffix.tar.gz"
gzip -t "/out/dist/node-$suffix.tar.gz"
# The V8 version and the features of WebAssembly with no flag.
# The features that the host does not have: features-absent.txt.
absent=$(awk -v a="$PKG_ARCH" '$1 == a { print $2 }' /recipe/features-absent.txt)
# shellcheck disable=SC2086 # absent is a list of words.
"$stage/bin/node" /recipe/features.mjs $absent > "/out/dist/node-$suffix.features.txt" || {
    cat "/out/dist/node-$suffix.features.txt" >&2
    die "node fails a feature of WebAssembly"
}
cat "/out/dist/node-$suffix.features.txt"

# Each input file of the link of node: its owner (node: the tree of the
# tarball; apk:NAME: a package of Alpine), its version, its licence and
# its source asset (scripts/pkg.py linked checks it). A file of the
# sysroot is of a package of the host in the sysroot.
apk list --installed > /work/apk.list
[ -z "$sysroot" ] || apk --root "$sysroot" list --installed > /work/apk-sysroot.list
python3 -I /scripts/link-inputs.py /work/maps/node.map "$tree/out" > /work/inputs.txt
grep -q '/libnode_crates\.a$' /work/inputs.txt || die "the link of node has no libnode_crates.a (Temporal)"
crates=$(sed -n 's/^license *= *"\(.*\)"$/\1/p' "$tree"/deps/crates/vendor/*/Cargo.toml | sort -u | paste -sd ';' -)
crates="$crates;std of Rust: $(apk list --installed rust | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')"
{
    echo "# The input files of the static link of node."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            # node_crates: the crates of deps/crates/vendor and the std
            # of Rust (rust of Alpine), with their licences.
            "$tree"/*/libnode_crates.a) printf '%s\tnode\t%s\t%s\t%s\n' "$f" "$PKG_VERSION" "$crates" "$name" ;;
            "$tree"/*) printf '%s\tnode\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            *)
                root=/ list=/work/apk.list rel=$f
                case $f in
                    "$sysroot"/*) [ -z "$sysroot" ] || root=$sysroot list=/work/apk-sysroot.list rel=${f#"$sysroot"} ;;
                esac
                pv=$(apk --root "$root" info -W "$rel" 2> /dev/null | sed -n 's/.* is owned by //p')
                [ -n "$pv" ] || die "no owner of the input $f of the link"
                pn=$(echo "$pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
                lic=$(awk -v p="$pv " 'index($0, p) == 1' "$list" |
                    sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
                printf '%s\tapk:%s\t%s\t%s\t-\n' "$f" "$pn" "${pv#"$pn"-}" "${lic:-unknown}"
                ;;
        esac
    done < /work/inputs.txt
} > "/out/dist/node-$suffix.linked.txt"
grep -q "	node	" "/out/dist/node-$suffix.linked.txt" || die "linked.txt has no file of node"

{
    echo "# The packages of Alpine in the build of node $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# Node.js $PKG_SOURCE_REF $PKG_SOURCE_COMMIT. The libraries of the link: node-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    [ -z "$sysroot" ] || echo "# The packages of the host $PKG_ARCH in the sysroot $sysroot follow the packages of the container."
    sort /work/apk.list
    [ -z "$sysroot" ] || sort /work/apk-sysroot.list
} > "/out/dist/node-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
