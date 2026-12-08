The static tools that the owner and the sibling projects ask for after
issue #1: the bare binary assets, the catalog, the sources of a package,
the build cache, the other architectures, and the list of the owner.

# T-010: Publish each binary as a bare asset BIN-ARCH-Linux-SET

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** S
**Status:** done

## Problem

The owner (2026-12-03, "Bare binaries") asks for each binary of a release as a bare asset `BIN-ARCH-Linux-SET` (for example `tmux-aarch64-Linux-full`), so that a consumer downloads it with no tar or zip.

## Premise

* Read: `scripts/assemble.sh`, `README.md` ("Releases").
* `ARCH` is `uname -m`: `x86_64` for the host amd64, `aarch64` for arm64.

## Approach

1. Add the key `set` to `pkg.toml` (default `full`).
2. In `scripts/assemble.sh`, copy each `./bin/NAME` of each archive to `NAME-ARCH-Linux-SET`, before `SHA256SUMS`.
3. Check that each bare asset has the bytes of its archive member.
4. Document the assets in `README.md`.

## Decision

* 2026-12-03: `scripts/assemble.sh` copies each regular file
  `./bin/NAME` of each archive to `NAME-UNAME_M-Linux-SET` before
  `SHA256SUMS`; `pkg.toml` takes `set` (default `full`). A run on the
  node assets gave `node-x86_64-Linux-full` and `node-aarch64-Linux-full`
  with the bytes of `./bin/node`. The published releases have no bare
  assets: a rebuild `NAME-VERSION.N` adds them (`T-017`).

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-03. The release `jq-1.8.2.1` (run 47064119774) has the bare
assets `jq-UNAME_M-Linux-full` for x86_64, aarch64, i686, armv7l, armv6l,
riscv64, ppc64le and s390x, and `actionlint-1.7.12` has them for x86_64
and aarch64. A download of `jq-riscv64-Linux-full` matches the signed
`SHA256SUMS` and runs `jq -c '.a|map(.*2)'` under qemu-riscv64.

# T-011: A catalog of the tools: published, missing, source and links, checked for drift

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** M
**Status:** done

## Problem

The owner (2026-12-03, "Catalog") asks for a programmable metadata file that tracks each tool: published, missing, its source, its download links. A check keeps it free of drift.

## Premise

* Read: `pkgs/*/pkg.toml`, the releases of the repository, the tool list of `docs/decisions.md`.

## Approach

1. `catalog/tools.toml`: each wanted tool, its package, its strategy (`mirror`, `recipe`, `nix`, `ppkg`), its upstream and its state.
2. `scripts/catalog.py check`: each package of `pkgs/` is in the catalog; each tool with a package has one; `render` writes the table of `README.md`; `releases` reads the published releases (in a workflow).
3. Run `catalog.py check` in `lint.yml`.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-03. `catalog/tools.toml` holds 95 tools: 12 published, 2 test
builds, 81 wanted. `scripts/catalog.py check --releases` gives 0 faults
against `pkgs/`, the table of `README.md` (between the markers) and the
releases of GitHub; `--self-test` gives 9 cases, 0 faults. `lint.yml`
runs both on each push. `docs/maintenance.md` (a release, step 5) sets a
tool to published.

# T-012: Mirror an official static release of upstream

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M2
**Priority:** P2
**Effort:** S
**Status:** done

## Problem

The owner (2026-12-03, "Sources of a package") prefers an official static binary of upstream when one works: pin it by SHA-256, mirror it, and post-process it when necessary.

## Premise

* Read: `scripts/pkg.py`, `scripts/build.sh`.

## Approach

1. A form of `pkg.toml` for a mirror: the asset URL and SHA-256 for each host, and the signature when upstream signs it.
2. A shared build script that downloads, checks, unpacks, checks that each binary is static, and writes the assets.
3. Prove it with one tool.

## Decision

* 2026-12-03: `[mirror]` of `pkg.toml` names the binaries
  (`binaries`), the arguments that print the version (`version-args`),
  and one `[[mirror.asset]]` (URL, SHA-256) for each host. `pkg.py env`
  gives `PKG_MIRROR_URL`, `PKG_MIRROR_SHA256` and `PKG_MIRROR_BINARIES` of
  the host. `scripts/mirror.sh` (the build) and `scripts/mirror-check.sh`
  (the check) serve each mirror package. `[source]` stays: its tarball is
  the source asset, and the build checks that the tag is the commit.
* 2026-12-03: a mirror lists each binary in `linked.txt` with the source
  of upstream; it cannot list what upstream linked. A mirror of a copyleft
  tool needs the source of each copyleft part that upstream linked
  (shellcheck: GMP), or a build from source.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-03. The dry run 47034389472 and the release run 47063544020 of
`actionlint` pass on both hosts. `actionlint-1.7.12` is published with
the signature, the bare binaries and the image; a download of
`actionlint-x86_64-Linux-full` matches `SHA256SUMS` and reports 1.7.12.

# T-013: Share a build cache across packages

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M2
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

The owner (2026-12-03, "Build cache") asks that packages share a build cache and build artifacts, so that a package reuses the work of another and builds faster.

## Premise

* Read: `.github/workflows/release.yml`, `scripts/build.sh`.
* Not measured: the time that a cache saves.

## Approach

1. A cache of downloads (sources by SHA-256) and of ccache, mounted into the build container, and kept by `actions/cache`.
2. Static libraries that several packages link (zlib, OpenSSL, ncurses) built once and reused, pinned by the SHA-256 of their recipe.
3. Measure the time of a build with and without the cache.

## Decision

* 2026-12-03: `scripts/prelude.sh` starts each build in the container.
  With `/cache` (`STATIC_PKGS_CACHE` of `scripts/build.sh`), ccache wraps
  the C and C++ compilers (`CCACHE_COMPILERCHECK=content`, 2 GiB), and
  Go and cargo keep their caches there. The build job of `release.yml`
  restores the newest cache of its host (`build-cache-ARCH-`, any
  package) and saves its own. A local build of jq 1.8.2 twice with one
  cache: 39 s and 21 s, 132 of 134 compiles from the cache, the same
  bytes of the archive.
* 2026-12-05: the download cache. `download` (`scripts/pkglib.sh`)
  calls `get_sum` (`scripts/pkglib2.sh`): with `/cache`, a file
  `/cache/src/SHA256` with that SHA-256 is the download, and a new
  download goes into it. `scripts/prelude.sh` keeps `/cache/src` at
  1 GiB or less, the files used last first. A local build of byacc twice
  with one cache: the second takes the tarball from the cache, and the
  archives are the same bytes. A bad file in the cache gives a new
  download.
* 2026-12-05: the cache of the dep prefixes. With `/cache`, `dep_hit`
  (`scripts/pkglib2.sh`) in each shared `dep_*` function (`dep_ac`,
  `dep_cmake`, `dep_zlib`, `dep_openssl`, `dep_ncurses`, ...) unpacks
  `/work/deps/NAME` from `/cache/deps/KEY-SHA256.tar`, and `dep_store`
  keeps a new prefix there. The function still fetches, checks and
  unpacks the source, and still calls `dep_use`. The key: the function
  and its arguments, the SHA-256 of `pkglib.sh` and `pkglib2.sh`, the
  machine, the release of Alpine, the exported variables but those of the
  package, the versions of the tools and `-dev` packages of Alpine, and
  the content of each earlier prefix. `scripts/prelude.sh` keeps
  `/cache/deps` at 1 GiB or less. kmod 34.4 (zlib, xz, zstd, OpenSSL) on
  amd64: 117 s with no cache, 133 s with a new cache, 56 s with ccache
  only, 28 s with each prefix from the cache. less 710 (ncurses, PCRE2):
  142 s and 85 s. The archives and `linked.txt` are the same bytes in
  each build. A bad file in the cache gives a new build. The key holds
  `SOURCE_DATE_EPOCH` (the date of the package): `libcrypto.a` of OpenSSL
  holds it ("built on"). Thus one package reuses its own prefixes, but
  two packages seldom share a prefix (dropbear and kmod: the same zlib,
  two keys; also `PKG_CONFIG` and the tools of Alpine differ).
* 2026-12-05: dry runs of #19 on the nine hosts. kmod, the second run
  (47505736706): each of its four deps comes from the cache on each
  host, and each build job takes 0 to 2 minutes; the first run
  (47502917655) took 1 to 12 minutes (12 under qemu-user).
* 2026-12-08: less, the second dry run (47972225058): ncurses and PCRE2
  come from the cache on each of the nine hosts, and each build job takes
  1 to 4 minutes.
* Two packages seldom share a prefix (the key holds `SOURCE_DATE_EPOCH`
  and `PKG_CONFIG` of the package). A fixed `SOURCE_DATE_EPOCH` and
  `PKG_CONFIG` for each dep can give shared prefixes; that changes the
  bytes of the next builds. It is not necessary for this entry.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-08. The download cache (`/cache/src`) and the cache of the dep
prefixes (`/cache/deps`) work on the nine hosts: the second dry runs of
kmod (47505736706) and less (47972225058) take each dep prefix from the
cache.

# T-014: Build for the other architectures of the sibling projects with zig cc

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** L
**Status:** partial

## Problem

The owner (2026-12-03, "Features and targets") asks for builds for each architecture that a sibling project targets, cross-compiled with `zig cc` where no native runner exists.

## Premise

* The survey of `T-015`: armv7 (musleabihf), riscv64, i686,
  loongarch64, ppc64le, and armv6 for podnet.
* The static qemu-user of `qemu-11.1.3.1` can run the checks of a foreign binary on an amd64 runner.

## Approach

1. A pinned zig toolchain (SHA-256).
2. Cross targets in `pkg.toml`, a cross build, and the checks under qemu-user.
3. Start with the tools that the survey names.

## Decision

* 2026-12-03, phase 1: a foreign host builds with the same recipe,
  natively, in the Alpine image of its platform, under the static
  qemu-user of `qemu-11.1.3.1` in binfmt_misc with the flag `F`
  (`scripts/binfmt.sh`) on an amd64 runner. i686 runs natively on amd64.
  The table `HOSTS` of `scripts/pkg.py` gives each host: its runner, its
  platform, its names of `uname -m`, the `uname -m` of its bare assets,
  and its qemu target. Each recipe checks its host with
  `scripts/host.sh`. The hosts: amd64, arm64, i686, armv7, armv6,
  riscv64, ppc64le, s390x.
* The image of Alpine has no loongarch64: that host needs `zig cc`
  (phase 2), as do the packages that are too slow under emulation (qemu,
  node).
* 2026-12-03: a local test registers `qemu-riscv64` of `qemu-11.1.3.1`
  in binfmt_misc, and the Alpine image of linux/riscv64 gives `uname -m`
  `riscv64`. jq is the pilot of the eight hosts.

* 2026-12-03: the dry run 47039045354 of jq passes on the eight hosts,
  and the release `jq-1.8.2.1` publishes them. A local build of jq for
  riscv64 under qemu-user takes 409 s (39 s on amd64).
* 2026-12-03, phase 2: loongarch64 needs no zig cc. Alpine publishes
  `alpine-minirootfs-3.24.4-loongarch64.tar.gz`, signed by its release
  key. `scripts/rootfs.sh` downloads it (SHA-256, signature of
  `scripts/keys/0482D84022F52DF1C4E7CD43293ACD0907D9495A.asc`) and imports it as the build image of the
  host loongarch64 (`linux/loong64`); `scripts/build.sh` uses it, and
  the recipes stay the same. A recipe with an old `config.guess` or
  `config.sub` takes the files of automake (jq: vendor/oniguruma). A local
  build of jq for loongarch64 takes 272 s and passes its check.
* 2026-12-03 and 2026-12-04: wave 1 (43 small C tools) is published for
  the nine hosts; wave 2a (10 packages) runs. The fixes of the foreign
  hosts are in `docs/HANDOFF.md` ("Lessons"). 54 packages build for the
  nine hosts; the order of the next waves is in `docs/HANDOFF.md`.
* 2026-12-04: wave 2b (openssh, util-linux, strace, sudo, shadow,
  nftables, unbound, wget, dbus, cryptsetup) takes the nine hosts. The
  build of openssl gives `-static-pie` to Configure: `-static` disables
  PIC and threads, and i686 then links the assembly of CAST (not PIC)
  into a static-pie. s390x is big-endian: no `ec_nistp_64_gcc_128`.
* 2026-12-05: wave 3 is published (#16 to #18): loongarch64 for dwarfs,
  age, fd, ripgrep, bubblewrap, tmux and socat, and the nine hosts for
  vim, binutils, skopeo, swtpm, python3 and gdb. virtiofsd has the six
  64-bit hosts: vm-memory 0.18.0 stops a 32-bit build. 93 of the 113
  packages build for the nine hosts. Of the others, 14 are mirrors (the
  hosts of the assets of upstream), proot has the hosts of upstream
  (amd64, arm64, i686, armv7, armv6), qemu-pcache and qemu-pcid are test
  builds, and qemu moves to podos (`T-018`). Open: node for the seven
  other hosts. Not measured: a build of V8 under qemu-user; it can go
  past the 6 hours of a job of GitHub, and then node needs a cross build.

## Prove

```sh
python3 -I scripts/pkg.py check
```

# T-015: Survey the sibling projects for the tools, the targets and the features they need

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M2
**Priority:** P1
**Effort:** S
**Status:** done

## Problem

The owner (2026-12-03) asks for a survey of the other projects of PodUtils: which static tools, architectures and features each one needs.

## Premise

* A worker reads the public repositories, issues and documents of PodUtils (read-only).

## Approach

1. A worker writes the survey: each project, each tool, each architecture, the evidence.
2. Add the result to the catalog (`T-011`) and to the work order.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-03. A worker cloned the 26 repositories of PodUtils (all read; 20
hold only a planned scope) and read their COORD issues. The projects with
code are podvm, podssh, podnet, podcrates, podrunner and podos. Each COORD
ask to static-pkgs is published or answered. The tools that they use,
by rank: openssh, curl, shellcheck, actionlint, cosign, zig with
cargo-zigbuild, cargo-deny, the openssl CLI, tar, gzip, xz and zstd with
xattrs, a static Docker bundle, skopeo, swtpm, dropbear, iproute2,
nftables, wireguard-tools, unbound, coredns; then python3, e2fsprogs,
xorriso, mtools, squashfs-tools, firecracker, cloud-hypervisor, websocat,
earlyoom, virtiofsd, passt. `catalog/tools.toml` holds each of them, with
the projects in `asked-by`. The architectures beyond x86_64 and aarch64,
by the number of projects: armv7 (musleabihf), riscv64, i686,
loongarch64, ppc64le, armv6 (podnet only); s390x only as a guest of
podvm and podos. podnet and podssh run their foreign CI jobs under the
qemu-user of a pinned `tonistiigi/binfmt` image; `qemu-11.1.3.1` can
take that place.

# T-016: Add the tools of the list of the owner

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** L
**Status:** done

## Problem

The owner (2026-12-03, "Tool list") asks for about 80 more static tools (`docs/decisions.md`), each with as many features as possible.

## Premise

* Read: the recipes of `pkgforge/pkgs.pkgforge.dev` (`web/src`), nixpkgs, ppkg, and the official releases of upstream.

## Approach

1. A worker classifies each tool (mirror, recipe, nix, ppkg, source) and writes the recipes in a worktree.
2. The lead merges each recipe, runs its dry run on both hosts, and publishes it.
3. The catalog (`T-011`) tracks each tool.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-03. Each tool of the list of the owner has a package or a
ruling: 112 of the 115 tools of `catalog/tools.toml` are published (121
releases), the last `zig-0.17.1`. qemu-pcache and qemu-pcid are test
builds; firecracker belongs to podos (COORD-004 of podos).


# T-017: Rebuild the published tools with all their features

**Source:** the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

The owner (2026-12-03, "Features and targets") asks for builds with as many features as possible. Some recipes leave features out: socat has no OpenSSL and no readline; busybox uses defconfig with `tc` off.

## Premise

* Read: `pkgs/*/README.md` (the features that each recipe leaves out).

## Approach

1. List the features that each recipe leaves out.
2. Add them where a pinned source makes it possible, and release `NAME-VERSION.1`.
3. State (2026-12-04): socat links OpenSSL 4.1.1. ripgrep has PCRE2
   (`rg -P`). git has libcurl with Mbed TLS (HTTPS remotes). The
   recipes have the other features, and each local build of amd64
   passes `check.sh`; the releases are open:
   * `git-2.56.1.2`: HTTP/2 (nghttp2) in libcurl, `git http-push`
     (expat), the host loongarch64.
   * `busybox-1.38.0.2`: `tc` (`patches/tc-cbq-linux-6.8.patch`), the
     host loongarch64.
   * `erofs-utils-1.9.4.2`: the host loongarch64. `erofs-utils-1.9.4.1`
     already has LZMA (liblzma of xz 5.8.4).
   * gawk: `gawk-5.4.2.1` already links GNU readline 8.3 on the nine
     hosts; `check.sh` tests it. No new release.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-05. Each recipe has the features that a pinned source makes
possible. The releases of the state of 2026-12-04 are published:
`git-2.56.1.2`, `busybox-1.38.0.2` and `erofs-utils-1.9.4.2`
(`catalog/tools.toml`).

# T-022: Interpreter scripts in the archives fail in a scratch container (GitHub #21)

**Source:** GitHub #21
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** open

## Problem

Six current releases ship executable scripts that need an interpreter.
In a scratch container they do not start (`exec /bin/wg-quick: no such
file or directory`): `git-2.56.1.2` (32 helpers in `bin/` and
`libexec/git-core/`, `/bin/sh` and `/usr/bin/perl`, among them
`git-filter-branch`, `git-mergetool` and stubs of disabled commands),
`xclip-0.13.1` (`xclip-copyfile`, `xclip-cutfile`, `xclip-pastefile`,
`/bin/sh`), `gdb-18.1.1` (`gdb-add-index`, `/bin/sh`),
`wireguard-tools-1.0.20260223.1` (`wg-quick`, `/bin/bash`) and
`findutils-4.11.0.2` (`updatedb`, `/bin/sh`). `python3-3.15.2.1` has two
files of its library with a shebang.

## Premise

* Read: the issue; the meta issue GitHub #28 verified `wg-quick` (the
  check reads only line 1 of the script). The other counts are not
  verified.

## Approach

1. A policy for each script: keep it and state its interpreter in the
   README of the package and the release notes, or remove it.
2. `scripts/pkg.py` or a shared check lists each file with a shebang
   in an archive, and fails on a script that the policy does not name.
3. A release `.N` for each changed package.

## Prove

```sh
python3 -I scripts/pkg.py check
```

# T-023: parallel of moreutils loses the output of done jobs (GitHub #23)

**Source:** GitHub #23
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** open

## Problem

`parallel` of `moreutils-0.70.1` loses the output of done jobs at times,
with exit 0, on amd64 and under qemu-user: `parallel echo -- a b` lost
output in 26 of 200 runs (only `a`, only `b`, or none). The reporter
gives the cause in `parallel.c`: `pipe_child` takes `read() == 0` as
success (the loop condition `>= 0`, about line 192) and does not stop at
the end of the file; the parent sends `SIGKILL` to the forward processes
of stdout and stderr at once after the workers stop (about lines 416 to
422), while data can still be in the pipe. The check runs the command
one time.

## Premise

* Read: the issue, `pkgs/moreutils/check.sh` (one run of `parallel`).
* Not reproduced in this repository.

## Approach

1. Reproduce with the loop of the issue.
2. A local patch (vendoring rule): the forward loops stop at the end of
   the file, the parent closes the write ends after the workers stop, and
   waits for the forward processes; no kill first.
3. The check repeats the test (for example 50 runs).
4. Release `moreutils-0.70.2` (`NAME-VERSION.N`).

## Decision

* 2026-12-08: the cause of the issue is correct (`parallel.c` of the
  commit of `0.70`, lines 192 and 416 to 423). A partial write also
  writes the start of the buffer again. The patch
  `pkgs/moreutils/patches/moreutils-0.70-parallel-drain.patch` stops the
  forward loops at the end of the file, tries again on `EINTR`, writes
  the remainder of a partial write, and closes the write ends in the
  parent before it waits for the forward processes (no `SIGKILL`). The
  pipe child of stderr closes its copy of the write end of stdout.
  `check.sh` runs `parallel echo -- a b` 60 times and a delayed job
  with stdout and stderr 30 times. Measured on amd64 (4 CPUs):
  `moreutils-0.70.1` lost output in 31 and 55 of 200 runs; the local
  build `moreutils-0.70.2` lost output in 0 of 200 runs, three times.
  The loop of `check.sh` stops the old binary at run 6 to 9 of 60. The
  same loops on the old s390x binary under qemu-user take 4 s and lose
  output in 11 of 60 and 1 of 30 runs. The release is
  `moreutils-0.70.2` (`NAME-VERSION.N`, VERSION `0.70`); `pkg.toml`
  has no release field. `check.sh` of the local build passes (3 s).

## Prove

```sh
python3 -I scripts/pkg.py check
```

# T-024: pasta of passt fails as root with EACCES before it joins the network namespace (GitHub #27)

**Source:** GitHub #27
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** open

## Problem

`pasta` of `passt-2026.10.02.1` fails when root starts it: "Started as
root, will change to nobody." then "Failed to join network namespace:
Permission denied", exit 1. As a user it passes. strace:
`openat(AT_FDCWD, "/proc/98/ns/net", O_RDONLY|O_LARGEFILE|O_CLOEXEC) =
-1 EACCES`. The drop to `nobody` comes before the helper opens the
namespace. The reporter saw it on amd64 and in system-emulated guests of
arm64, riscv64, loongarch64, ppc64le and s390x.

## Premise

* Read: the issue, `pkgs/passt/check.sh` (user mode only).
* Not reproduced in this repository. Not read: whether upstream pasta
  as root works on a distribution build (the cause can be the static
  build or upstream).

## Approach

1. Reproduce as root in a container with the release asset.
2. Find the cause in the source; a local patch (vendoring rule).
3. A root check beside the user check when `ck_root` can run.
4. Release `passt-2026.10.02.N`.

## Prove

```sh
python3 -I scripts/pkg.py check
```

# T-025: Align zig, cargo-zigbuild and cargo-deny with the pins of the siblings, and decide on cargo-nextest (GitHub #20)

**Source:** GitHub #20
**Category:** research
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** open

## Problem

podos builds `agent-box:dev` (`PodUtils/podcrates#306`, COORD-172) and
prefers the tools of static-pkgs. The versions differ: zig `0.16.0` in
podcrates, podvm and podssh against `0.17.1` here; cargo-zigbuild
`0.23.4` in podcrates and podssh against `0.24.1`; cargo-deny `0.20.2`
in the `deny.yml` of podcrates, podssh and podnet against `0.22.2` here
(and in `cloud-setup.sh --pinned-tools` of podcrates). shellcheck
`0.12.0` and actionlint `1.7.12.1` agree. cargo-nextest is not a
package; COORD-172 lists it, but no workflow or script of the siblings
calls it. The index of the tools of `agent-box:dev` must stay
consumable by `pod-release` (cargo-deny and node have no index:
`T-020`).

## Premise

* Read: the issue; the meta issue GitHub #28 verified the versions in
  `catalog/tools.toml` on 2026-12-08.
* Not measured: a build of the siblings with zig `0.17.1` and
  cargo-zigbuild `0.24.1`.

## Approach

1. Publish the versions that the siblings pin beside the current ones
   when a sibling needs the old version (a package per version), or
   state in a COORD issue that the siblings can move to the new ones.
2. A decision on cargo-nextest: a mirror of the static release of
   upstream when podos keeps it in `agent-box:dev`.

## Prove

```sh
python3 -I scripts/catalog.py check
```

# T-026: The post-quantum state of openssl, openssh, dropbear and curl (PodUtils/podcrates#294)

**Source:** PodUtils/podcrates#294
**Category:** research
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** open

## Problem

The audit of post-quantum cryptography of PodUtils
(`PodUtils/podcrates#294`) asks static-pkgs for the post-quantum state of
its openssl, openssh, dropbear and curl (the key exchange groups and
signatures that each binary offers), and later for a post-quantum
co-signature of a release when `pod-release` supports it (`PodUtils/podcrates@T-830`).

## Premise

* Read: the row of static-pkgs in the issue (the meta issue GitHub #28).
* Not tested: the post-quantum key exchange of dropbear and curl.

## Approach

1. Run each binary of the current release and list its post-quantum
   groups (for example `openssl list -kem-algorithms`, `ssh -Q kex`).
2. Record the result in the README of each package; answer by a COORD
   issue `(to podcrates)`.

## Prove

```sh
python3 -I scripts/pkg.py check
```

# T-027: Test the kernel features of the foreign hosts outside qemu-user (GitHub #26)

**Source:** GitHub #26
**Category:** measurement
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** open

## Problem

qemu-user gives no user namespaces, seccomp, ptrace or netlink of
netfilter. The checks of the foreign hosts skip these features or fail
for the environment: `slirp4netns-1.3.7.1` fails at
`setns(CLONE_NEWNET): Operation not permitted` on the eight foreign
hosts; bubblewrap, gdb, strace, proot, iproute2, nftables and passt skip
some tests. The login test of OpenSSH and the root test of shadow skip on
each host with no root. A defect of a foreign binary in these features
stays hidden.

## Premise

* Read: the issue and its follow-up comment (podos TCG guests passed the
  feature tests of the reporter).
* The release `podos-20261204-36fdae2` has the TCG guest kernels and
  QEMU system emulators.

## Approach

1. The verify command of `T-021` gives each check a state: pass, fail,
   skip of the environment, or not tested.
2. Run the feature checks of the foreign hosts in a TCG guest of podos
   (a kernel and an image of podos under qemu-system), or on a test
   machine (`[test machine] requested`).

## Prove

```sh
python3 -I scripts/pkg.py check
```
