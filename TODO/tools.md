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
**Status:** partial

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
* Next: measure the hits of the dep cache in the next runs of
  `release.yml` (the lines `dep NAME: the prefix from the dep cache`).
  If packages must share prefixes, give each dep a fixed
  `SOURCE_DATE_EPOCH` (the date of its source) and a fixed `PKG_CONFIG`.
  That changes the bytes of the next builds; no release needs the bytes
  of an earlier release (`AGENTS.md`, section 2).

## Prove

```sh
python3 -I scripts/pkg.py check
```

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
  `scripts/keys/0482D840...asc`) and imports it as the build image of the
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
