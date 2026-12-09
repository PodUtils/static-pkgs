# node

Node.js 26.14.0 (LTS), fully static with musl (`--fully-static`), for a
Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64). It runs the `unkernel` rung of podvm: Linux on
wasm64, which needs JSPI, memory64 and SIMD of WebAssembly. V8 14.6 has
each of them with no flag; Node.js 24 (V8 13.6) needs
`--experimental-wasm-jspi`. It also has the Temporal API (the global
`Temporal`, from the Rust crate temporal_rs) from the release
`26.14.0.2`.

## Assets

For each host ARCH (`amd64`, `arm64`, `i686`, `armv7`, `armv6`,
`riscv64`, `ppc64le`, `s390x`, `loongarch64`) and release RELEASE (`26.14.0`, or
`26.14.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `node-RELEASE-linux-ARCH.tar.gz` | `./bin/node` |
| `node-RELEASE-linux-ARCH.features.txt` | the V8 version, and for each feature of WebAssembly (`simd`, `memory64`, `jspi`) and `temporal` `yes` when it runs with no flag, else `no` and the error (`features.mjs`, "Hosts") |
| `node-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `node-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build (of the container, and of the sysroot of a cross build), its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `node-v26.14.0.tar.xz` | the release tarball of upstream, with the source of each dependency in `deps/` |
| `SHASUMS256.txt`, `SHASUMS256.txt.sig` | the SHA-256 of the files of the release of upstream, and its signature by a release key of Node.js |

## Temporal

`configure --v8-enable-temporal-support` stops when it finds no cargo
or rustc. `build.sh` installs `rust` and `cargo` of Alpine. cargo builds
`deps/crates` (temporal_rs, temporal_capi and the crates of ICU4X)
offline (`--frozen`) from `deps/crates/vendor` of the tarball into the
static library `node_crates`. A host of `build.cross` also gets `rust`
of Alpine of the host in the sysroot: rustc of Alpine has the target
`TRIPLE-alpine-linux-*` of each arch of Alpine, and `/work/rustsys` gives
it the std of amd64 and of the host (`cross_rust` of `cross.sh`; the two
packages must have the same version). `config.gypi` gets
`cargo_rust_target`. `linked.txt` gives the licences of `libnode_crates.a`
(the licences of the vendored crates and of the std of Rust; none is
copyleft). `features.mjs` adds a day to a `Temporal.PlainDate` and reads
the offset of a `Temporal.ZonedDateTime` in Europe/Berlin.

## Hosts

amd64, arm64 and i686 build natively in the Alpine image of their
platform (i686 on an amd64 runner, under `linux32`). A build of V8 under
qemu-user goes past the 300 minutes of a job: the hosts of `build.cross`
(armv7, armv6, riscv64, ppc64le, s390x, loongarch64) build in the
container of amd64 (`cross.sh`):

* clang 22 of Alpine with `--target=TRIPLE`, the GNU ld of
  `binutils-APKARCH`, and the sysroot `/sysroot` with `musl-dev`,
  `libstdc++-dev`, `gcc` and `linux-headers` of the host (`apk --root
  /sysroot --arch APKARCH`, the keys of Alpine for the host).
* `configure --dest-cpu=CPU --no-cross-compiling`: the build is the
  build of a native host. Each program of the build (torque, mksnapshot,
  node_mksnapshot, the tools of ICU) is of the host, and the qemu-user of
  `qemu-11.1.3.1` in binfmt_misc (`scripts/binfmt.sh`) runs it. Thus V8
  uses no simulator, and `node` has the startup snapshot and the code
  cache of a native build.
* armv6: the CPU `arm1176jzf-s` (the armhf of Alpine: ARMv6KZ, VFPv2, no
  NEON), and `arm_version` 6 in `config.gypi`: V8 takes its baseline,
  ARMv6 with VFPv2. qemu-user runs the programs of the build and of the
  checks with the CPU `arm1176` (`cross_cpu` of `cross.sh`): an
  instruction of ARMv7 stops them.
* armv7: the flags of Node.js (`-march=armv7-a -mfpu=vfpv3`): a CPU with
  VFPv3-D32.
* ppc64le: `-mcpu=power9`; s390x: `-march=z14` (the flags of Node.js).
* s390x: `-Dv8_host_byteorder=big`: else V8 builds its simulator of
  s390x for a little-endian host. The build stops when the makefiles
  define `V8_TARGET_ARCH_S390_LE_SIM`.

`features-absent.txt` gives each feature of WebAssembly that a host does
not have, with the reason. `features.mjs` gets them: each one must give
`no`, and each other feature `yes`.

Fixes of the source in `build.sh` (each with its reproducer):

* armv7, armv6: the headers of `deps/openssl/config` test `__ILP32__`
  (x32) before `__arm__`, and clang defines `__ILP32__` on each 32-bit
  target. The test of x32 becomes `__ILP32__` and `__x86_64__`.
* armv6: `YIELD_PROCESSOR` of V8 is the instruction `isb` (of ARMv7)
  from ARMv6. It becomes an instruction of ARMv7 and later only.
* s390x: `DirectMmap` of abseil puts the arguments of `mmap` in memory
  for `syscall(SYS_mmap)`, and `syscall()` of musl does that again: the
  kernel gives `EINVAL`. It calls `mmap()` of musl.
* s390x: `configure` takes `icu_endianness` from the byte order of
  python (of amd64), and node got the ICU data of little-endian (Intl
  stops). `config.gypi` gets `icu_endianness` `b`: icupkg swaps the data.
* loongarch64: `deps/openssl` has no assembly for loongarch64:
  `--openssl-no-asm` (`cross.sh`).

* i686: the assembly of OpenSSL for `linux-elf` has the NASM lines
  `%ifdef __CET__` and `%endif`; GNU as stops. They become `#ifdef` and
  `#endif`.
* i686: `src/strings/string-hasher.cc` of V8 calls `_mm_cvtsi128_si64`
  (x86_64 only) when `__SSE2__` is defined. The SSE2 path is for x86_64
  only.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `python3`, `g++`, `make` and
   `linux-headers` (a host of `build.cross`: also clang and the sysroot,
   "Hosts"). The Alpine packages are not pinned:
   `components.txt` records them.
2. It downloads the tarball, `SHASUMS256.txt` and its signature. It
   checks the signature by `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356`
   (`keys/`; a releaser in `README.md` of the source), the SHA-256 of the
   tarball in `SHASUMS256.txt`, and the SHA-256 of `pkg.toml`.
3. It fetches the tag `v26.14.0`, checks that it is the commit
   `193c052e408b17c35a6c867858c16bcdfe89f5da`, and checks that each file
   of the commit that is in the tarball has the same bytes. The tarball
   leaves out some files of the commit.
4. It runs `./configure --fully-static` and `make`. Node.js builds its
   dependencies (V8, libuv, OpenSSL, ICU and the others) from `deps/` of
   the tarball.
5. It strips `node`, checks that it is static and that it reports
   `v26.14.0`, and writes the archive.
6. It runs `features.mjs` and writes `features.txt`.
7. It reads the map that GNU ld writes for the link of `node`
   (`scripts/link-inputs.py`), and writes `linked.txt`.

`check.sh` runs on the runner after the build (a foreign host under
qemu-user, with the CPU of `cross_cpu`): the member of the archive,
`check-static.sh` of podcrates, `--version`, `features.mjs` again (the
features of the host pass, and the output is `features.txt`), a hash of `node:crypto`
and a format of `Intl`, and `scripts/pkg.py linked` on `linked.txt`.

## Licence

Node.js is MIT. The dependencies in `deps/` have their licences in
`LICENSE` of the source (V8 BSD-3-Clause, OpenSSL Apache-2.0, ICU
Unicode-3.0, libuv MIT and others); none asks for the source of a static
link. The tarball is an asset all the same. The binary also links musl
(MIT) and the runtime of GCC (`libstdc++.a`, `libgcc.a`, `libgcc_eh.a`):
the GCC Runtime Library Exception 3.1 allows their static link with no
condition on the source (`[[exception]]` of `pkg.toml`). A host of
`build.cross` links the same packages of Alpine of the host, from the
sysroot (`/sysroot/usr/lib/...` in `linked.txt`, the owner `apk:NAME` of
the sysroot).

The recipe is of this repository (0BSD).
