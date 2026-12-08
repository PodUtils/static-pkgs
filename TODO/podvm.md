The packages that `PodUtils/podvm` asks for by its issue
`PodUtils/podvm#718` (COORD-277 of podvm, to static-pkgs): static
user-mode emulators, more system emulators with their firmware, and a
static Node.js with JSPI.

# T-005: Add qemu-user for nine targets and qemu-system for riscv64, loongarch64, ppc64 and s390x to qemu (PodUtils/podvm#718)

**Source:** PodUtils/podvm#718
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** S
**Status:** done

## Problem

podvm asks for these static binaries for the hosts `linux-amd64` and
`linux-arm64` (`PodUtils/podvm#718`, asks 1 and 2):

* The user-mode emulators `qemu-aarch64`, `qemu-arm`, `qemu-riscv64`,
  `qemu-loongarch64`, `qemu-ppc64le`, `qemu-ppc64`, `qemu-s390x`,
  `qemu-i386`, `qemu-x86_64`. podvm uses them in its emulate tier (which
  needs a static program) and in a rung that registers qemu-user in
  binfmt_misc in its own user namespace with the `F` flag (Linux 6.7 and
  later; measured by podvm on Linux 6.18 on 2026-12-02).
* The system emulators `qemu-system-riscv64`, `qemu-system-loongarch64`,
  `qemu-system-ppc64`, `qemu-system-s390x` beside `x86_64` and `aarch64`,
  with their firmware in `share/qemu`.
* `qboot.rom` for x86_64: a PVM guest resets under SeaBIOS, and boots
  under qboot.

podvm pins each asset by its URL and SHA-256.

## Premise

* Read: `pkgs/qemu/build.sh`, `pkgs/qemu/check.sh`, `pkgs/qemu/pkg.toml`,
  and the assets of the release `qemu-11.1.3`.
* Measured on 2026-12-02: `qemu-data-11.1.3-linux-amd64.tar.gz` already
  holds `qboot.rom`, `opensbi-riscv64-generic-fw_dynamic.bin`,
  `edk2-loongarch64-code.fd`, `slof.bin`, `skiboot.lid` and
  `s390-ccw.img`: the build installs each firmware of QEMU.
* Not measured: the build time of 15 targets on the runners. The run of
  `qemu-11.1.3` (2 targets) took 35 minutes at most.

## Approach

1. Add the 4 system targets and the 9 `NAME-linux-user` targets to
   `targets` of `pkgs/qemu/pkg.toml`. Configure QEMU with
   `--enable-linux-user`.
2. Derive the binaries from the targets in `build.sh` and `check.sh`:
   `NAME-softmmu` gives `qemu-system-NAME`, `NAME-linux-user` gives
   `qemu-NAME`. Each binary gets its archive, the static check, the
   version check and its lines in `linked.txt`.
3. In `check.sh`, check the new firmware files, boot each new system
   emulator (and `q35` with `qboot.rom`) until the time limit, and run the
   static `qemu-img` under the user-mode emulator of the host.
4. Release `qemu-11.1.3.1` from `release.yml`: a dry run first, then the
   release.

## Decision

* 2026-12-02: the release is `qemu-11.1.3.1`, a rebuild of QEMU 11.1.3
  with more targets. `qemu-11.1.3` stays as it is.
* 2026-12-02: the dry run 46835667231 of `release.yml` at commit
  `8a02425` passes on both hosts (build and check: 20 minutes on amd64,
  12 minutes on arm64) and in assemble. On each host: each of the 16
  binaries passes `check-static.sh` and reports 11.1.3; the 6 system
  emulators boot their firmware (also `q35` with `qboot.rom`) until the
  time limit; the user-mode emulator of the host runs the static
  `qemu-img`; `linked.txt` has 0 faults.

## Prove

```sh
python3 -I scripts/pkg.py check
shellcheck -s sh pkgs/qemu/build.sh pkgs/qemu/check.sh
gh workflow run release.yml -R PodUtils/static-pkgs --ref main -f package=qemu -f release=11.1.3.1 -f dry_run=true
```

## Done

2026-12-02, commit `a672660`. The owner told the session to publish
(Q1). The run 46859795287 of `release.yml` (`qemu` `11.1.3.1`,
`dry_run: false`) passes build, check, assemble and publish on both
hosts. The release `qemu-11.1.3.1` has 46 assets; `SHA256SUMS` gives
each asset but itself and the attestation. A download of
`qemu-riscv64`, `qemu-system-s390x` and `qemu-img` (linux-amd64) matches
`SHA256SUMS`; each binary is static-pie and reports 11.1.3.

# T-006: Add a fully static Node.js with JSPI for linux-amd64 and linux-arm64 (PodUtils/podvm#718)

**Source:** PodUtils/podvm#718
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** M
**Status:** done

## Problem

podvm asks for a static Node.js 24 or later (musl, `--fully-static`) for
`linux-amd64` and `linux-arm64`, with JSPI (`--experimental-wasm-jspi`
on 24, on by default later) (`PodUtils/podvm#718`, ask 3). It runs the
`unkernel` rung of podvm: Linux 7.3 on wasm64 with an AArch64 JIT
(`PodUtils/podos` takes the kernel bundle). The release records the V8
version and which wasm features (JSPI, memory64, SIMD) the binary has.

## Premise

* Read on 2026-12-02: `https://nodejs.org/dist/index.json`. Node.js
  26.14.0 (LTS, 2026-11-30) has V8 14.6.202.34. Node.js 24 has V8 13.6.
* From the V8 feature status, not measured here: JSPI is on by default
  from V8 13.7, memory64 from V8 13.3, SIMD from V8 9.1. The check of the
  package measures each feature with the binary.
* A second package needs `T-001` (the `qemu` hardcodes of
  `scripts/pkg.py` and `release.yml`).
* Not measured: the build time of Node.js on the runners (4 CPUs).

## Approach

1. Add `pkgs/node/` with the release tarball of Node.js 26.14.0, pinned
   by its SHA-256 and checked against `SHASUMS256.txt` signed by the
   release key of upstream (`pkgs/node/keys/`).
2. Build in the pinned Alpine image with `./configure --fully-static`
   and the bundled dependencies of Node.js; write `linked.txt` from the
   map of GNU ld (`scripts/link-inputs.py`).
3. In `check.sh`: the static check, `--version`, `process.versions.v8`,
   and a WebAssembly module for each feature (JSPI, memory64, SIMD) with
   no flag. Write the V8 version and the features into an asset
   `node-RELEASE-linux-ARCH.features.txt`.
4. Release `node-26.14.0` from `release.yml`: a dry run first.

## Decision

* 2026-12-02: Node.js signs `SHASUMS256.txt`, not the tarball.
  `[source]` of `scripts/pkg.py` takes the key `sums`: the signature signs
  that file, and the file gives the SHA-256 of the tarball. The release
  carries `SHASUMS256.txt` and `SHASUMS256.txt.sig` as source assets.
* 2026-12-02: `pkgs/node/features.mjs` runs three modules of WebAssembly
  with no flag (SIMD, memory64, JSPI with `WebAssembly.Suspending` and
  `WebAssembly.promising`). On Node.js 22.23.5 of this host (V8 12.4) it
  gives `simd yes`, `memory64 yes`, `jspi no`, and a module with a
  32-bit memory fails the memory64 test.
* 2026-12-02: the local build of `node-26.14.0` for `linux-amd64`
  (`scripts/build.sh`, Docker) and its `check.sh` pass. `node` is
  static-pie, passes `check-static.sh`, and reports `v26.14.0`.
  `features.txt` gives `v8 14.6.202.34-node.58`, `simd yes`,
  `memory64 yes`, `jspi yes` with no flag. `linked.txt` has 38 files of
  the tarball, 8 of musl and 5 of the runtime of GCC (the
  `[[exception]]` entries), and 0 faults.
* 2026-12-02: the dry run 46836608510 of `release.yml` at commit
  `1ab6132` passes on both hosts (build and check: 84 minutes on amd64,
  90 minutes on arm64) and in assemble. On each host `node` is
  static-pie, reports `v26.14.0`, and gives `v8 14.6.202.34-node.58`,
  `simd yes`, `memory64 yes`, `jspi yes`; `linked.txt` has 0 faults. The
  binary of amd64 has the same build id as the local build
  (`4a41ba5746008ddceda15e2d49c4dd19c92017ad`).

## Prove

```sh
python3 -I scripts/pkg.py check
shellcheck -s sh pkgs/node/build.sh pkgs/node/check.sh
gh workflow run release.yml -R PodUtils/static-pkgs --ref main -f package=node -f release=26.14.0 -f dry_run=true
```

## Done

2026-12-02, commit `a672660`. The owner told the session to publish
(Q1). The run 46859799431 of `release.yml` (`node` `26.14.0`,
`dry_run: false`) passes build, check, assemble and publish on both
hosts. The release `node-26.14.0` has 13 assets; `SHA256SUMS` gives each
asset but itself and the attestation. The downloaded
`node-26.14.0-linux-amd64.tar.gz` matches `SHA256SUMS`; `bin/node` is
static-pie (build id `4a41ba5746008ddceda15e2d49c4dd19c92017ad`, the
same as the local build and the dry run), reports `v26.14.0`, and
`features.mjs` gives `v8 14.6.202.34-node.58`, `simd yes`,
`memory64 yes`, `jspi yes`. The `features.txt` of both hosts give the
same lines.

# T-007: Add a static erofs-utils (mkfs.erofs --tar=f) for linux-amd64 and linux-arm64 (PodUtils/podcrates#288)

**Source:** PodUtils/podcrates#288
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** S
**Status:** done

## Problem

podcrates asks for a static erofs-utils by COORD-163
(`PodUtils/podcrates#288`), for the rootless disk image of podvm
(`PodUtils/podvm#668`; `PodUtils/podcrates@T-1391` is blocked on it). podvm needs
a static `mkfs.erofs` that builds an image from a full tar stream on
stdin (`--tar=f`) with no privileges. The image keeps numeric owners,
setuid modes, hard links, symlinks, late directory metadata, and the
xattrs `system.posix_acl_access`, `security.capability` and `user.*`. The
archive holds `./bin/mkfs.erofs`, `./bin/fsck.erofs` and
`./bin/dump.erofs`. erofs-utils publishes source only.

## Premise

* Read on 2026-12-02: `PodUtils/podcrates#288` (author `MEMBER`). The
  newest tag of erofs-utils is `v1.9.4` (commit
  `f36cadb5c563995ab3aa8572a60ed6b721b9557d`).
* Not measured: which xattrs and modes `--tar=f` keeps with no root.

## Approach

1. Add `pkgs/erofs-utils/` (v1.9.4, musl, static, lz4 and zstd as
   `[[dep]]` from pinned sources, no selinux).
2. In `check.sh`, build an image from a tar stream with each property,
   with no root, and check each property with `fsck.erofs` and
   `dump.erofs`.
3. Dry run, then release `erofs-utils-1.9.4` from `release.yml`.
4. Answer by a COORD issue of static-pkgs `(to podcrates)` that names the
   release.

## Prove

```sh
python3 -I scripts/pkg.py check
shellcheck -s sh pkgs/erofs-utils/build.sh pkgs/erofs-utils/check.sh
gh workflow run release.yml -R PodUtils/static-pkgs --ref main -f package=erofs-utils -f release=1.9.4 -f dry_run=true
```

## Done

2026-12-02, commit `ceb178d`. The dry run 46966892090 of `release.yml`
passes on both hosts: the three binaries are static and report 1.9.4; as
uid 65534 the check builds images (no compression, lz4hc, zstd) from a
PAX tar stream with `--tar=f IMG /dev/stdin`, and `fsck.erofs`,
`dump.erofs`, `fsck.erofs --extract` and an inode reader of the on-disk
form find each property (owners, setuid mode, hard link, symbolic link,
late directory metadata, the three xattrs); `linked.txt` has 0 faults.
The run 46967684272 on the tag published `erofs-utils-1.9.4`; on a
download, sigstore-python gives `OK: SHA256SUMS`, and the image runs
`mkfs.erofs` 1.9.4 with lz4, lz4hc, deflate and zstd. COORD-004 (`#5`)
answers COORD-163 with the release.

# T-008: Test build of qemu-user with the persistent translation cache of podvm (PodUtils/podvm#727)

**Source:** PodUtils/podvm#727
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** S
**Status:** done

## Problem

podvm asks by COORD-282 (`PodUtils/podvm#727`, author `MEMBER`) for a
test build of the nine qemu-user targets of QEMU 11.1.3 with its patch
series for a persistent translation cache (`QEMU_PCACHE`, `PodUtils/podvm@T-2127`): the patches 0001 to 0014 of the branch `wip/qemu-patches`
(commit `48dc84f1`), for an amd64 host, as a workflow artifact or a
pre-release, with the static checks and the smoke tests run with
`QEMU_PCACHE` unset and set. podvm measures it before a release.

## Premise

* Read on 2026-12-02: `PodUtils/podvm#727` and the 14 patches at
  `48dc84f1d797bc6529cd4d3a9cd2537482bcb3fa`. Patch 0010 limits the cache
  to x86_64 hosts.
* Not measured: whether the series applies to the checked tarball with
  `git apply`, and the cache with the static-pie build of this repository.

## Approach

1. `scripts/pkg.py`: a key `patches` (files `patches/NAME.patch` of the
   package, applied in order, each a source asset), `PKG_PATCHES` in
   `env`. `scripts/build.sh` mounts `pkgs/` read-only at `/pkgs`.
2. `pkgs/qemu/build.sh`: apply `PKG_PATCHES` after the checks of the
   source; the owner of the files in `linked.txt` is `PKG_NAME`.
3. `pkgs/qemu-pcache/`: the nine user targets, the host amd64, the 14
   patches; `build.sh` runs `/pkgs/qemu/build.sh`; `check.sh` runs the
   smoke tests with no cache, an empty cache, the warm cache and the
   verify mode.
4. A dry run of `release.yml`: its artifact `assets` is the test build.
   A dry run of `qemu` proves that `pkgs/qemu` builds as before.
5. Answer by a COORD issue of static-pkgs `(to podvm)` with the run and
   the artifact.

## Prove

```sh
python3 -I scripts/pkg.py check
shellcheck -s sh pkgs/qemu/build.sh pkgs/qemu-pcache/build.sh pkgs/qemu-pcache/check.sh
gh workflow run release.yml -R PodUtils/static-pkgs --ref main -f package=qemu-pcache -f release=11.1.3 -f dry_run=true
```

## Done

2026-12-02, commit `e3dcdbe`. Each of the 14 patches applies with `git
apply` on the checked tarball. The dry run 46977349611 of `release.yml`
(`qemu-pcache` `11.1.3`, host amd64) passes build, check, assemble and
image: each emulator and `qemu-img` is static and reports 11.1.3;
`qemu-x86_64` (with the `qemu-img` of the build) and `qemu-aarch64`
(with the arm64 `qemu-img` of `qemu-11.1.3.1`) give the same output with
no cache, an empty cache, the warm cache and `QEMU_PCACHE_VERIFY=1`; the
cache holds one file (35548 KiB, 44260 KiB); `linked.txt` has 0 faults.
The dry run 46973863722 of `qemu` passes on both hosts with the same
build script. The artifact `assets` (id `15658801650`, until 2026-12-16)
is the test build. COORD-005 (`#6`) answers COORD-282. A release waits
for a new ask of podvm.

* `release.yml` handles a package of one host: one artifact comes with
  no directory `out-ARCH`, and buildx writes one platform with no
  directory `linux_ARCH`. Not tested: the job `push` of a run on a tag
  for one platform (no release of one host yet).

# T-009: Test build of qemu-system-x86_64 with the PCID of x86 for TCG (PodUtils/podvm#726)

**Source:** PodUtils/podvm#726
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** S
**Status:** done

## Problem

podvm asks by COORD-281 (`PodUtils/podvm#726`, author `MEMBER`) to keep
a QEMU 11.1.3 patch that gives TCG the PCID of x86 (`PodUtils/podvm@T-2129`), and
to build a static `qemu-system-x86_64` from it as a workflow artifact or
a pre-release, with the boot checks run with `-smp 4`. Under TCG each
write of CR3 empties the whole software TLB; a PVM guest writes CR3 at
each system call. podvm measures the build before a release.

## Premise

* Read on 2026-12-03: the body of `PodUtils/podvm#726` (the search API;
  `read.` gives only the patch block). The patch is in the body
  (602 lines, 9 files).
* Measured on 2026-12-03: `git apply --check` of the patch passes on the
  files of `qemu-11.1.3.tar.xz`. QMP `query-cpu-model-expansion` of `max`
  under TCG gives `pcid` false on the `qemu-system-x86_64` of
  `qemu-11.1.3.1`.
* The session missed this issue on 2026-12-02: it was opened while the
  issue monitor was down. COORD-288 (`PodUtils/podvm#733`) named it.

## Approach

1. `pkgs/qemu-pcid/`: the target `x86_64-softmmu`, the hosts amd64 and
   arm64, the patch in `patches/`; `build.sh` runs `/pkgs/qemu/build.sh`.
2. `check.sh`: the static and version checks, `pcid` true under TCG
   (false on the control of `qemu-11.1.3.1`), and four boots with
   `-smp 4`.
3. A dry run of `release.yml`: its artifact `assets` is the test build.
4. Answer by a COORD issue of static-pkgs `(to podvm)`.

## Prove

```sh
python3 -I scripts/pkg.py check
shellcheck -s sh pkgs/qemu-pcid/build.sh pkgs/qemu-pcid/check.sh
gh workflow run release.yml -R PodUtils/static-pkgs --ref main -f package=qemu-pcid -f release=11.1.3 -f dry_run=true
```

## Done

2026-12-03, commit `5c0c472`. The dry run 47016492217 of `release.yml`
(`qemu-pcid` `11.1.3`) passes on both hosts: `qemu-system-x86_64` and
`qemu-img` are static and report 11.1.3; QMP gives `pcid` true for the
CPU model `max` under TCG, and false for the control of `qemu-11.1.3.1`;
the four boots with `-smp 4` run until the time limit; `linked.txt` has
0 faults. The artifact `assets` (id `15678205750`, until 2026-12-17) is
the test build. COORD-006 (`#7`) answers COORD-281, and says that
COORD-288 is read: no cross-LKL patch, no TCG plugins in a static build.

* The first dry run 47015341306 failed: `x86_64-softmmu` also fetches
  the subproject dtc (its source asset was missing), and an arm64 host
  has no KVM for an x86_64 guest. Commit `5c0c472` fixes both.
