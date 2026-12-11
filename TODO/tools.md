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
**Status:** done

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
* 2026-12-08: node takes the nine hosts. i686 builds natively (local
  build: 44 minutes with a warm ccache; check.sh passes; simd, memory64
  and jspi yes). The six other foreign hosts are in `build.cross` of
  `pkg.toml`: clang of Alpine and a sysroot of the host in the container
  of amd64, `configure --no-cross-compiling`, and qemu-user runs the
  programs of the build (`pkgs/node/cross.sh`). V8 has a port for each
  host; armv6 uses the ARMv6 baseline of V8 (VFPv2, no NEON).

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-10. The release `node-26.14.0.1` is published for the nine
hosts (the publish run 48272430250, the run on the tag 48331824532).
`sh scripts/verify-release.sh node-26.14.0.1` gives 0 faults: sums,
digest, bundle and index pass, and static and bare pass on each of the
nine hosts. The check of each host is `untested` on this machine; the
step Check of `release.yml` ran it. Node was the only open item. The
packages with fewer than nine hosts are the ones that the note of
2026-12-05 names (mirrors, test builds, qemu, virtiofsd) and the PRoot
packages (`pkgs/proot`, `pkgs/proot-rootless`: PRoot has code for five
architectures only).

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
**Status:** done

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

## Decision

* 2026-12-08: The policy. Keep a command of upstream in POSIX sh; it
  needs `/bin/sh` and its tools on the host, and the README tells so.
  Keep a script of another interpreter only when it is the main
  interface of the package (`wg-quick`, `/bin/bash`; the static `bash`
  of this repository supplies it). Keep a file of a library that the
  interpreter of the package reads (`python3`). Remove each other script.
  A script has no bare asset, and the body of the release lists each
  script with its interpreter.
* 2026-12-08: The check. The file `scripts.txt` of a package (for
  example `pkgs/git/scripts.txt`) gives each script: `PATTERN
  INTERPRETER REASON`. `scripts/check-scripts.py`, run by
  `scripts/build.sh` after each build of each package, fails on a script
  that no line names, on a line that names no script, and on a syntax
  error of `sh -n` or `bash -n`. The scan of the 127 amd64 archives of the
  111 current releases found scripts in 6 packages only.
* 2026-12-08: The list. `git`: remove the 9 stubs of the commands in
  Perl or Python (`bin/git-cvsserver`, `libexec/git-core/git-archimport`,
  `git-cvsexportcommit`, `git-cvsimport`, `git-cvsserver`,
  `git-instaweb`, `git-p4`, `git-send-email`, `git-svn`); keep the 10 sh
  commands (`git-submodule`, `git-mergetool`, `git-difftool--helper`,
  `git-filter-branch`, `git-merge-octopus`, `git-merge-one-file`,
  `git-merge-resolve`, `git-quiltimport`, `git-request-pull`,
  `git-web--browse`) and the 14 sample hooks (data: git does not run
  `*.sample`; `fsmonitor-watchman.sample` is Perl). `xclip`: keep
  `xclip-copyfile`, `xclip-cutfile`, `xclip-pastefile` (sh). `gdb`: keep
  `gdb-add-index` (sh). `findutils`: keep `updatedb` (sh; it also needs
  `/usr/bin/sort`, and `BINDIR` and `LIBEXECDIR`). `wireguard-tools`:
  keep `wg-quick` (bash). `python3`: keep `fetch_macholib` (sh) and
  `rot_13.py` (`/usr/bin/env`), files of its library.
* 2026-12-08: Each kept script ran in a scratch container with the
  static busybox at `/bin/sh` (and the static bash at `/bin/bash` for
  `wg-quick`): `xclip-copyfile`, `gdb-add-index`, `updatedb` (a
  database for `locate`), `wg-quick --help`, `git submodule add` and
  `status`. Next releases: `git-2.56.1.3`, `xclip-0.13.2`,
  `gdb-18.1.2`, `findutils-4.11.0.3`, `wireguard-tools-1.0.20260223.2`
  (no bare asset of a script, the list in the body). `python3` needs no
  new release.
* 2026-12-08: Local amd64 builds: `wireguard-tools 1.0.20260223.2`,
  `xclip 0.13.2` and `git 2.56.1.3` pass `check-scripts.py` (1, 3 and 24
  scripts) and `check.sh`; the build of git removes the 9 stubs.
  `scripts/assemble.sh` on the assets of wireguard-tools gives no bare
  asset `wg-quick-*` and the list of scripts in the body.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-08. Call C3 of `docs/decisions.md`. Published with the list of
scripts in the notes and no bare asset of a script: `git-2.56.1.3` (no
stubs of Perl and Python commands), `wireguard-tools-1.0.20260223.2`,
`xclip-0.13.2`, `gdb-18.1.2`, `findutils-4.11.0.3`.

# T-023: parallel of moreutils loses the output of done jobs (GitHub #23)

**Source:** GitHub #23
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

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

## Done

2026-12-08. `moreutils-0.70.2` is published for the nine hosts (the dry
run 47974112287, the publish 47974661036). Its check runs `parallel` 90
times.

# T-024: pasta of passt fails as root with EACCES before it joins the network namespace (GitHub #27)

**Source:** GitHub #27
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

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

## Decision

* 2026-12-08: the defect is of upstream, not of the recipe. A plain
  glibc build of upstream `cba3570` gives the same fault as root. The
  fault starts at upstream `7bf1595` (2026_09_25); upstream
  `2026_12_04.a39d958` has the same code. Cause: as root, pasta changes
  to nobody in `isolate_user()`, and the kernel makes the process and
  the child of `pasta_start_ns()` non-dumpable. The open of
  `/proc/PID/ns/net` of the child then needs `CAP_SYS_PTRACE` in the
  initial user namespace, and gives `EACCES`. Fix:
  `pkgs/passt/patches/pasta-root-netns.patch`: the child opens
  `/proc/self/ns/net` and sends the descriptor to the parent
  (`SCM_RIGHTS`). The patch keeps the change to nobody, the
  non-dumpable state and the drop of the capabilities. `check.sh` runs
  pasta as root with `ck_root`. It skips only with no root and no sudo,
  under qemu-user, on `Unable to create user namespace: Operation not
  permitted`, or when nobody cannot open `/dev/net/tun`. Result: a local
  amd64 build of `passt-2026.10.02.2` passes both checks in a
  privileged container; the asset of `passt-2026.10.02.1` fails the
  root check. The foreign hosts need a dry run of `release.yml`.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-08. `passt-2026.10.02.2` is published (the dry run 47975861996,
the publish 47979799114). Its check runs pasta as root on the native
hosts amd64, i686 and arm64, and it passes.

# T-025: Align zig, cargo-zigbuild and cargo-deny with the pins of the siblings, and decide on cargo-nextest (GitHub #20)

**Source:** GitHub #20
**Category:** research
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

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

## Decision

* 2026-12-08, facts. Pins in the default branch of each sibling (static-pkgs:
  zig `0.17.1`, cargo-zigbuild `0.24.1`, cargo-deny `0.22.2`, and no
  cargo-nextest; `cargo-deny` has `0.22.3` upstream on this date):

  | Tool | Repo: file:line | Pin |
  | --- | --- | --- |
  | zig | podcrates: .github/workflows/ci.yml:45, adoption.yml:37, nightly.yml:23, scripts/cloud-setup.sh:41 | 0.16.0 |
  | zig | podvm: scripts/cloud-setup.sh:44, scripts/common/bootstrap-env.sh:69 | 0.16.0 |
  | zig | podssh: .github/workflows/release.yml:240, :311 | 0.16.0 |
  | zig | podnet: .github/workflows/release.yml:194 | 0.16.0 |
  | zig | podos: `kernels/toolchain.env:16` (URL at :17) | 0.16.0 |
  | cargo-zigbuild | podcrates: ci.yml:47, adoption.yml:39, nightly.yml:25, scripts/cloud-setup.sh:55 | 0.23.4 |
  | cargo-zigbuild | podssh: release.yml:242, :313 | 0.23.4 |
  | cargo-zigbuild | podnet: release.yml:198 | 0.24.1 (already moved; podnet notes: 0.24.0 and later fix loongarch64) |
  | cargo-deny | podcrates: .github/workflows/deny.yml:20 | 0.20.2 |
  | cargo-deny | podnet: deny.yml:20 | 0.20.2 |
  | cargo-deny | podssh: deny.yml:34 (`taiki-e/install-action`) | 0.20.2 |
  | cargo-deny | podcrates: scripts/cloud-setup.sh:152 (`--pinned-tools`) | 0.22.2 from static-pkgs (already uses this repository) |
  | cargo-nextest | none of the five | no pin; scripts/agent/check.sh of podcrates and podnet do not call it |

  podvm and podos have no cargo-deny, no cargo-zigbuild and no
  cargo-nextest pin. The `rust-toolchain.toml` of podcrates, podvm and
  podos has channel `1.99`; podssh and podnet have none that matters here.
  The siblings fetch zig from ziglang.org (and community mirrors), not
  from static-pkgs, and cargo-deny from the release of upstream by SHA-256.
* 2026-12-08, upstream assets. All three old versions are static and
  available upstream:
  zig `0.16.0` is in `index.json` of ziglang.org for x86_64, aarch64, arm,
  x86, riscv64, powerpc64le, s390x, and loongarch64 (the SHA-256 of x86_64
  is the one that the siblings pin). cargo-zigbuild `v0.23.4`
  has `cargo-zigbuild-x86_64-unknown-linux-musl.tar.xz` (SHA-256
  `9e3cf734...`, the sibling pin); for the other hosts PyPI has the
  wheels (as for 0.24.1). cargo-deny `0.20.2` has the musl `tar.gz` for
  x86_64 and aarch64 (SHA-256 `9f12ed4c...` and `995c82be...`).
  cargo-nextest `0.9.152` (2026-11-13) has `x86_64-unknown-linux-musl`
  and `aarch64-unknown-linux-musl` `tar.gz` assets, each with `.sha256`
  and `.b2`; its other Linux assets are glibc (gnu, riscv64gc). Not run:
  the static check of the nextest binaries (a local run was refused);
  `scripts/mirror.sh` runs it at the build.
* 2026-12-08, mirror model: `pkgs/zig`, `pkgs/cargo-zigbuild` and
  `pkgs/cargo-deny` are mirrors (`[mirror]` with a `[[mirror.asset]]` for
  each host; `scripts/mirror.sh` checks SHA-256, minisign for zig, and the
  static link). A mirror of an old version is one new `pkg.toml` (a
  directory pkgs/NAME-OLD/ or a rename, since one directory holds one
  version) with the same form; the work is small, but each package makes
  nine builds in each release.
* 2026-12-08, recommendation: (1) Do not publish old versions now. Open a
  COORD issue `(to all)`: the current versions (zig 0.17.1,
  cargo-zigbuild 0.24.1, cargo-deny 0.22.2) are in static-pkgs; podnet
  already runs cargo-zigbuild 0.24.1; each sibling moves its pins and
  reports a break. Note that 0.17.1 is not built with any sibling
  (premise). (2) Publish an old version as a separate mirror package only
  when a sibling reports a break that it cannot fix: zig 0.16.0 first,
  since it is the widest pin (five repos). (3) Mirror cargo-nextest
  `0.9.152` (new pkgs/cargo-nextest, hosts amd64 and arm64 from the
  musl assets) only when podos asks for it in `agent-box:dev` by a COORD
  issue: no sibling calls it today. (4) Update the catalog entry of
  cargo-deny to 0.22.3 in a separate task (upstream moved on 2026-12-08).

## Prove

```sh
python3 -I scripts/catalog.py check
```

## Done

2026-12-08. The pins of the siblings and the assets of upstream are
recorded (above). COORD-011 (GitHub #32, to all) asks each sibling to
move to the current versions or to name an old version. cargo-nextest
gets a mirror when podos asks for it.

# T-026: The post-quantum state of openssl, openssh, dropbear and curl (PodUtils/podcrates#294)

**Source:** PodUtils/podcrates#294
**Category:** research
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** done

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

## Decision

* 2026-12-08, measured on the amd64 binaries of the current releases
  (each shipped binary is static; OpenSSL 4.1.1 in openssl, openssh and
  curl):

  | Package (release) | Key exchange | Signature | Tested |
  | --- | --- | --- | --- |
  | openssl (`openssl-4.1.1.1`) | KEM: ML-KEM-512, -768, -1024. TLS groups: X25519MLKEM768, SecP256r1MLKEM768, SecP384r1MLKEM1024, curveSM2MLKEM768, MLKEM512/768/1024 (also X448MLKEM1024 in the KEM list) | ML-DSA-44/65/87, SLH-DSA (12 sets) | local `s_server`/`s_client` with `-groups X25519MLKEM768`: negotiated group `X25519MLKEM768`, TLS 1.3 |
  | openssh (`openssh-10.6.2.1`) | `mlkem768x25519-sha256`, `mlkem768nistp256-sha256`, `sntrup761x25519-sha512` (and `@openssh.com`) | key type `ssh-mldsa44-ed25519` (+ certificate) | `ssh` to static `dropbear`: default kex `mlkem768x25519-sha256`; `sntrup761x25519-sha512` also worked |
  | dropbear (`dropbear-2026.94.1`) | `mlkem768x25519-sha256`, `sntrup761x25519-sha512` (upstream `DROPBEAR_MLKEM768` and `DROPBEAR_SNTRUP761` are `1` in `default_options.h`; the recipe has no `localoptions.h`) | none | `ssh` client of openssh to the dropbear server: both kex worked; `dbclient` to `dropbear` login ok, its kex not shown |
  | curl (`curl-8.23.0.1`) | `X25519MLKEM768` (default list of OpenSSL 4.1.1) | not applicable | `https://pq.cloudflareresearch.com/` and `https://www.google.com/`: `X25519MLKEM768` with `--curves X25519MLKEM768`; `x25519` with `--curves x25519`; default offers `X25519MLKEM768` too; `cdn-cgi/trace` shows `kex=X25519MLKEM768` |

* 2026-12-08, result: no binary lacks a post-quantum group that its
  upstream version has. No build option is missing, so no recipe change is
  proposed. Limits: this tests the key exchange only; `dbclient` kex is
  not shown by the binary (read from source); the curl test ran through a
  CONNECT proxy (the certificate issuer was the true one); the amd64
  binaries only (the other hosts build the same source). The README of
  each of the four packages has a "Post-quantum" section.
* 2026-12-08, open: no post-quantum certificate chain or co-signature of
  a release is in scope (`PodUtils/podcrates@T-830`); OpenSSL 4.1.1
  can sign with ML-DSA, so a co-signature would need support in
  `pod-release` and in Sigstore, not in the binaries.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-08. The four binaries offer the post-quantum groups of their
upstream versions (above, and the README of each package). COORD-009
(GitHub #30) gives the table to podcrates.

# T-027: Test the kernel features of the foreign hosts outside qemu-user (GitHub #26)

**Source:** GitHub #26
**Category:** measurement
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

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

## Decision

* 2026-12-08: `scripts/verify-release.sh --run-checks` gives each line
  `check: ...` of a `check.sh` one state: `pass`, `skip-env`, `fail` or
  `untested`. A line with the word `skip` or `skipped` is `skip-env`
  (`skips` is a result, as in "rg skips hidden files"). A check that
  exits with a code other than 0 is `fail`, with its last line. A host
  whose programs this machine cannot run (no native run, no entry of
  binfmt_misc) is `untested`. The matrix shows the worst state of each
  host in this order: fail, absent, untested, skip-env, pass.
* The probe of a host reads the ELF header and binfmt_misc. It does not
  run the program: on ENOEXEC, execvp runs the file with `/bin/sh`.
* 2026-12-08: `scripts/guest-check.sh HOST TAG [DIR]` runs the
  `check.sh` of a release in a TCG guest: the `qemu-system-*` and the
  `tcg-*` kernel of `podos-20261205-1ba8863` and the Alpine 3.24.4
  minirootfs with `python3`, `binutils`, `util-linux-misc` and `sudo`
  (`docs/maintenance.md`, "Check a foreign host in a guest"). It runs the
  check as the user `check` (with `sudo`) and as root.
* podos has no `qemu-system-arm`, and `tcg-arm64` has no
  `CONFIG_COMPAT`. armv7 and armv6 run in `qemu-system-aarch64` with
  `linux-virt` 6.18.60 of the Alpine netboot of aarch64 (`CONFIG_COMPAT`,
  module `tun`), under `linux32`. This tests the 32-bit binaries on a
  64-bit kernel (compat system calls), not on a 32-bit ARM kernel.
* pivot_root(2) refuses the rootfs of an initramfs on Linux 6.18 (bwrap:
  `pivot_root: Invalid argument`). The init copies the files to a tmpfs
  and runs `switch_root`.
* Results (each run as the user and as root; each other line `pass`;
  the test in a scratch container is `skip-env`: no docker in the guest):

  | host | package | kernel feature test | user | root | guest s |
  |---|---|---|---|---|---|
  | riscv64 | slirp4netns-1.3.7.1 | tap0 in a network namespace (setns) | pass | pass | 15 |
  | armv7 | slirp4netns-1.3.7.1 | the same | pass | pass | 29 |
  | armv6, ppc64le, s390x, loongarch64 | slirp4netns-1.3.7.1 | the same | pass | pass | 14 to 41 |
  | riscv64 | bubblewrap-0.13.1.2 | a sandbox of new namespaces | pass | pass | 11 |
  | armv7 | bubblewrap-0.13.1.2 | the same | pass | pass | 24 |
  | armv6, ppc64le, s390x, loongarch64 | bubblewrap-0.13.1.2 | the same | pass | pass | 12 to 34 |
  | s390x | passt-2026.10.02.2 | pasta as the user and as root | pass | pass | 56 |
  | riscv64, armv7, armv6, ppc64le, loongarch64 | passt-2026.10.02.2 | the same | pass | pass | 16 to 36 |
  | riscv64 | strace-7.3.1 | ptrace | pass | pass | 13 |
  | riscv64 | gdb-18.1.1 | gdbserver | pass | pass | 35 |
  | riscv64 | openssh-10.6.2.1 | login to sshd | skip-env | pass | 50 |
  | riscv64 | nftables-1.1.7.1 | `nft -c` (netlink) | skip-env | pass | 14 |
  | riscv64 | iproute2-7.3.0.1 | ip, ss, tc on lo | pass | pass | 21 |
  | riscv64 | shadow-4.20.4.1 | useradd in a root directory | skip-env | pass | 26 |
  | armv7, armv6 | proot-5.5.0.1 | proot -b, -0, -r and care | pass | pass | 30, 31 |
  | s390x | python3-3.15.2.1 | the test of the modules | pass | pass | 449 |
  | s390x | util-linux-2.42.4.3 | the check of util-linux | pass | pass | 191 |

  The skips of the user: openssh, shadow and nftables test `id -u`, not
  `sudo`; the run as root passes them.
* A GitHub runner (amd64, 4 CPUs, no KVM) runs the guest of six foreign
  hosts of one package in sequence in about 1 to 5 minutes for a small
  package and about 45 minutes for python3 (s390x 449 s, the slowest
  emulation; this machine also ran a build of node). The limit of 6
  hours is far. A workflow is not part of this entry.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-08. `scripts/guest-check.sh` runs the check of a release in a TCG
guest of podos, as the user and as root. `verify.yml` with
`guest_checks: true` (the run 48064108263) passed for
`passt-2026.10.02.2` on armv7, armv6, riscv64, ppc64le, s390x and
loongarch64 on a GitHub runner. armv7 and armv6 run in an aarch64 guest
under `linux32` (no 32-bit ARM kernel).

# T-028: node with the Temporal API (Rust temporal_rs in V8)

**Source:** the dry run 48057631117 of `node-26.14.0.1` (2026-12-08); the owner, 2026-12-03 ("Features and targets")
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

## Problem

The configure of Node.js 26.14.0 prints "WARNING: cargo not found!
Support for Temporal will be disabled." and "rustc not found!". V8
builds the Temporal API from the Rust crate temporal_rs. The static node
of static-pkgs has no `Temporal` global. The owner asks for each tool
with as many features as possible.

## Premise

* Read: the log of the dry run (armv6 job) and `pkgs/node/build.sh`
  (no Rust in the container).
* Not measured: whether `node-26.14.0` has `Temporal` (the same recipe
  with no Rust: it has none), the extra build time, and the Rust targets
  of the six cross hosts (Alpine `rust` is for the host only).

## Approach

1. Add `rust` and `cargo` of Alpine to the build of amd64, arm64 and
   i686, and check `typeof Temporal` in `features.mjs`.
2. For the cross hosts, a pinned Rust toolchain with the musl target of
   each host (rustup by SHA-256, or the Rust of the Alpine sysroot under
   qemu-user), or record the hosts with no Temporal in
   `features-absent.txt`.
3. Release `node-26.14.0.N`.

## Decision

* 2026-12-09: rust and cargo of Alpine (1.96.1; Node.js needs 1.86).
  rustc of Alpine has the target `TRIPLE-alpine-linux-*` of each arch of
  Alpine. A host of `build.cross` gets the package `rust` of the host in
  its sysroot, and a sysroot of rustc with the std of amd64 and of the
  host (`cross_rust` of `pkgs/node/cross.sh`). A local probe builds
  `deps/crates` for riscv64 offline (13 MB `libnode_crates.a`), and a
  staticlib of Rust links and runs for riscv64, armv6 and s390x under
  qemu-user. No host goes to `features-absent.txt` for Temporal.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-10. `node-26.14.0.1` has Temporal (Rust in V8) on the nine
hosts (the publish run 48272430250, the run on the tag 48331824532).
The asset `NAME-linux-HOST.features.txt` of each of the nine hosts has
the line `temporal yes`. `sh scripts/verify-release.sh node-26.14.0.1`
gives 0 faults.

# T-029: A static Apptainer and each helper program that it runs

**Source:** the owner, 2026-12-08 ("There's a need for static apptainer, it will be used similar to incus, also needs all the tools it depends on like slirp4netns etc.")
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** L
**Status:** done

## Problem

The owner asks for a static Apptainer that a consumer uses as the incus
client of `pkgs/incus`: download the assets of a release and run them on
any Linux host. Apptainer also needs each tool that it runs (the owner
names slirp4netns). Upstream publishes no static binary: its packages
(rpm, deb) link glibc and bundle dynamic helpers. Each binary of a
release must be static (no `PT_INTERP`, no `DT_NEEDED`).

## Premise

* Read: Apptainer 1.6.0 (the latest stable release, 2026-12-01):
  `INSTALL.md`, `mconfig`, `mlocal/frags/*.mk`,
  its script compile-dependencies, `dist/rpm/apptainer.spec.in`,
  `internal/pkg/util/bin/bin.go` (each external program and its search
  path), `pkg/util/apptainerconf/config.go` (`binary path`),
  `internal/pkg/buildcfg/confgen/gen.go` (the relocation),
  `internal/pkg/image/driver/imagedriver.go` (the FUSE helpers).
* The helpers that Apptainer runs, and their state in `pkgs/`:
  `squashfuse_ll`/`squashfuse` (missing), `fuse2fs` (e2fsprogs: off),
  `fuse-overlayfs` (present), `gocryptfs` (missing), `mksquashfs` and
  `unsquashfs` (squashfs-tools: present), `proot` (present, upstream
  proot-me; the rpm bundles the fork of rootless-containers),
  `newuidmap`/`newgidmap` (shadow: present), `cryptsetup` (present),
  `stdbuf`, `truncate`, `dd` (coreutils), `nsenter`, `mount`, `getopt`
  (util-linux), `mkfs.ext3` (e2fsprogs). The CNI plugins are vendored
  and built by the Makefile of Apptainer. Apptainer 1.6.0 runs no runc,
  crun, conmon, slirp4netns or sqfstar.
* Not static by design: `fakeroot` of Debian (`libfakeroot.so` for
  `LD_PRELOAD`) and `offsetpreload.so` of Apptainer.
* Not packaged: `archivemount`/`fuse-archive`/`ratarmount` (a tar
  archive as an image), the PRoot of rootless-containers.
* Measured (2026-12-08, amd64, local): `scripts/build.sh` and `check.sh`
  of squashfuse 0.6.5, gocryptfs 2.7.0, e2fsprogs 1.47.4.2 and apptainer
  1.6.0 pass. With the archives of these packages and of squashfs-tools
  4.7.5.1 and fuse-overlayfs 1.18.1 in one PREFIX: `apptainer build` of
  a SIF image from a sandbox (mksquashfs by the link of
  `libexec/apptainer/bin`); in an Alpine container as a user (seccomp
  unconfined, `--device /dev/fuse`, mode 0666): `apptainer exec` of the
  SIF image (squashfuse_ll mounts it), `apptainer overlay create` and
  `exec --writable` (fuse2fs mounts the overlay partition with
  `offset=`, fuse-overlayfs joins them). With `/dev/fuse` mode 0600,
  squashfuse_ll of the user fails to open it.
* Measured (2026-12-09, amd64, the published squashfuse-0.6.5,
  gocryptfs-2.7.0, e2fsprogs-1.47.4.2 and a local build of apptainer
  1.6.0, in an Alpine container as a user with `/dev/fuse`): `apptainer
  build --passphrase` makes a SIF image with a partition "Gocryptfs
  squashfs", and `exec --passphrase` runs it (squashfuse_ll, then
  gocryptfs, then squashfuse_ll of the plain image).
* `--net` is not measured: the non-setuid tree allows `--net` as root
  only ("network requires root or a suid installation"), and root of
  this VM, also in a privileged container, stops with "Requesting
  capability set 0x000001ffffffffff while permitted capability set is
  0x000001fffeffffff" (no CAP_SYS_RESOURCE). The CNI plugins bridge and
  firewall need `iptables` on the host ("failed to locate iptables").
* Not measured: `exec` on a GitHub runner (the dry run 48147964147
  passed the check on nine hosts), an encrypted SIF image of root
  (cryptsetup), `--fakeroot` with `/etc/subuid`.

## Approach

1. `pkgs/apptainer` (1.6.0): the tarball of upstream (with `vendor/`),
   Go and cgo with musl, libseccomp 2.6.2 as a `[[dep]]`,
   `--without-suid --without-libsubid --prefix=/usr/local`,
   `-static-pie`. `gowrap.sh` gives each Go link a map of GNU ld for
   `linked.txt`. A patch gives `fuse2fs` the option `offset=` in place
   of `offsetpreload.so`. The archive has the relative links
   `libexec/apptainer/bin/NAME -> ../../../bin/NAME` of the helpers: a
   consumer unpacks each archive into one PREFIX.
2. `pkgs/squashfuse` (0.6.5) and `pkgs/gocryptfs` (2.7.0): new recipes.
3. `pkgs/e2fsprogs`: `fuse2fs` with libfuse 3.18.3 (release
   `1.47.4.2`).
4. Dry runs of `release.yml` for each of the nine hosts: the helpers
   first, then Apptainer. Record each host that fails, with the reason.
5. Releases on a ruling of the owner, then the entries of
   `catalog/tools.toml`.

## Decision

* No setuid: a tree with `starter-suid` does not relocate
  (`relocatePath` stops), and a release has no setuid file. The
  relocatable tree works from any PREFIX; a run as a user needs user
  namespaces of the host.
* The helpers stay in their own packages (each with its source assets);
  the archive of Apptainer links them by relative links, not copies.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh squashfuse 0.6.5 amd64 OUT/squashfuse
sh scripts/build.sh gocryptfs 2.7.0 amd64 OUT/gocryptfs
sh scripts/build.sh e2fsprogs 1.47.4.2 amd64 OUT/e2fsprogs
sh scripts/build.sh apptainer 1.6.0 amd64 OUT/apptainer
CHECK_STATIC=PATH/TO/podcrates/scripts/check-static.sh sh pkgs/apptainer/check.sh OUT/apptainer/dist 1.6.0 amd64
```

## Done

2026-12-09. The helpers `squashfuse-0.6.5`, `gocryptfs-2.7.0` and
`e2fsprogs-1.47.4.2` (fuse2fs) are published for the nine hosts, and
`verify-release.sh` gives 0 faults for each. `apptainer-1.6.0` is
published for the nine hosts (the dry run 48147964147, the run on the tag
48226377130). On amd64 a user ran a SIF through squashfuse_ll, a
writable overlay through fuse2fs and fuse-overlayfs, and an encrypted SIF
through gocryptfs. Not measured: `--net` (root only in a tree with no
setuid; the CNI plugins need iptables), `--fakeroot` with `/etc/subuid`,
and exec on the foreign hosts. T-030 and T-031 add archivemount and the
PRoot of rootless-containers (`apptainer-1.6.0.1`).

# T-030: A static archivemount-ng for the archive images of Apptainer

**Source:** T-029 (Apptainer 1.6.0 mounts a tar archive with ratarmount, fuse-archive or archivemount; its rpm bundles archivemount-ng)
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

## Problem

Apptainer 1.6.0 mounts an archive file (a tar archive as an image) as a
user with the first of `ratarmount`, `fuse-archive` or `archivemount`
that it finds (`internal/pkg/image/driver/imagedriver.go`). static-pkgs
has none of them: the static Apptainer of T-029 cannot mount an archive
image as a user.

## Premise

* Read: the rpm spec of Apptainer 1.6.0 bundles archivemount-ng `1b`
  (C++, libarchive, libfuse 3); its upstream is
  git.sr.ht/~nabijaczleweli/archivemount-ng, and Debian has the tarball.
* Measured (2026-12-09, amd64, local): `scripts/build.sh archivemount
  1.3` and its `check.sh` pass (archivemount 1c, libarchive 3.8.11 with
  zlib, bzip2, xz, zstd and lz4, libfuse 3.18.3; `linked.txt` 0
  faults). As root in a container with `/dev/fuse`, archivemount mounts
  a tar.gz and a file reads. With apptainer 1.6.0.1 (local) in one
  PREFIX, as a user: `apptainer exec --bind d.tar.gz:/data:archive-src=/`
  reads a file of the archive.
* Not measured: the other eight hosts.

## Approach

1. A new package archivemount: archivemount-ng from its pinned source, with the
   libarchive of `pkgs/libarchive` and libfuse 3.18.3 as `[[dep]]`.
2. Add the link `libexec/apptainer/bin/archivemount` to the archive of
   Apptainer in its next release.

## Decision

* The source is the signed `.orig.tar.gz` of Debian (the same files as
  the signed tag `1c` of sr.ht): pkg.py refuses the `~` of the URL of
  sr.ht. The version is `1.3` for `1c` (pkg.py takes digits and dots).
* Done: `pkgs/archivemount` and the link in `pkgs/apptainer` (release
  `1.6.0.1`). Open: a dry run of nine hosts and the releases.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh archivemount 1.3 amd64 OUT/archivemount
CHECK_STATIC=PATH/TO/podcrates/scripts/check-static.sh sh pkgs/archivemount/check.sh OUT/archivemount/dist 1.3 amd64
```

## Done

2026-12-10. `archivemount-1.3` is published. `apptainer-1.6.0.1`
links it (the publish run 48272424251, the run on the tag 48286873495).
`sh scripts/verify-release.sh apptainer-1.6.0.1` gives 0 faults (sums,
digest, bundle, index, static and bare on nine hosts). The catalog names
`apptainer-1.6.0.1`.

# T-031: The PRoot of rootless-containers for the builds of Apptainer as a user

**Source:** T-029 (Apptainer 1.6.0 runs proot around mksquashfs in a build as a user; its rpm bundles PRoot 5.4.0-rootless.3 of rootless-containers)
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

## Problem

In a build as a user, Apptainer runs `proot -S / mksquashfs`
(`internal/pkg/image/packer/squashfs.go`) so that the files keep the
owner and group that umoci stores in the extended attribute
`user.rootlesscontainers`. The fork of rootless-containers reads that
attribute; the proot of `pkgs/proot` (proot-me 5.5.0) does not, so each
file of the image belongs to root.

## Premise

* Read: the rpm spec of Apptainer 1.6.0 (`PRoot_version
  5.4.0-rootless.3`, github.com/rootless-containers/PRoot); the fork
  needs protobuf-c and talloc.
* Measured (2026-12-09, amd64, local): `scripts/build.sh proot-rootless
  5.4.0.4` and its `check.sh` pass: `-V` gives 5.4.0-rootless.4, and a
  chown under `-0` stays in `user.rootlesscontainers` (the real owner
  stays). With apptainer 1.6.0.1 (local) as a user in a container:
  `apptainer build t.sif oci:DIR` of an OCI layout with a file of owner
  1234:5678 gives that file the owner 1234/5678 in the squashfs
  (`unsquashfs -lln`). With `APPTAINER_IGNORE_PROOT=1`, or with the
  proot of the release proot-5.5.0.1 at the link, the owner is 0/0.
  A sandbox source loses the attribute in the copy of the build: the
  owner is 0/0 with each proot.
* Not measured: the hosts arm64, i686, armv7 and armv6. PRoot 5.4.0 has
  code for x86_64, x86, arm, arm64 and sh4 only (`src/arch.h`).

## Approach

1. A package of the fork from its pinned commit, with protobuf-c and
   talloc as `[[dep]]`, under a name that does not clash with
   `pkgs/proot`.
2. Point the link `libexec/apptainer/bin/proot` of the archive of
   Apptainer to it in its next release.

## Decision

* The package is `proot-rootless` with the program `bin/proot-rootless`:
  `bin/proot` of `pkgs/proot` stays in the same PREFIX. Apptainer looks
  for the name `proot` only (`FindBin`: `libexec/apptainer/bin`, then
  `PATH`), so `pkgs/apptainer` (release `1.6.0.1`) links
  `libexec/apptainer/bin/proot -> ../../../bin/proot-rootless`.
* The tag is `v5.4.0-rootless.4` (Apptainer 1.6.0 pins rootless.3;
  rootless.4 adds the header libgen.h for musl). The version is
  `5.4.0.4` (pkg.py takes digits and dots).
* Done: `pkgs/proot-rootless` and the link. Open: a dry run of the five
  hosts and the releases.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh proot-rootless 5.4.0.4 amd64 OUT/proot-rootless
CHECK_STATIC=PATH/TO/podcrates/scripts/check-static.sh sh pkgs/proot-rootless/check.sh OUT/proot-rootless/dist 5.4.0.4 amd64
```

## Done

2026-12-10. `proot-rootless-5.4.0.4` is published for its five hosts.
`apptainer-1.6.0.1` links it (the publish run 48272424251, the run on
the tag 48286873495). `sh scripts/verify-release.sh apptainer-1.6.0.1`
gives 0 faults. Not measured: a build of an image as a user on the
hosts arm64, i686, armv7 and armv6.

# T-032: A static rungvx of gvx with the patches of the TUN, inotify, netlink, console and link socket (GitHub #33)

**Source:** GitHub #33
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

podvm runs gVisor (systrap) as a user on hosts with no KVM (podvm#793).
The `rungvx` of gfire-sigs/gvx has no real TUN for wireguard-go and
tailscaled, no `/dev/console`, and no link mode from the CLI. Five
patches of upstream issues (gfire-sigs/gvx#472, #473, #474, #475 and
#478) add them. static-pkgs has no package of gvx.

## Premise

* Read: GitHub #33 (author of the team) and the bodies of the five
  upstream issues (open on 2026-12-10). Each body has one diff.
* Measured (2026-12-10): the tag `v0.37.10002026120700` is the tag object
  `c227af77` (SSH signature) of the commit `199c1285`. The release of
  upstream has no source tarball; the archive of GitHub of the tag has
  the SHA-256 `6d0b38a6...` in two downloads. The proxy of the session
  refuses `github.com/.../archive/` (repository not enabled); a git fetch
  of the tag works. The five diffs apply to the tag with `git apply` and
  with `patch -F0`.
* Measured: `go.mod` asks for `go 1.27.4`; the Go of Alpine 3.24.4 is
  1.26.12. Go 1.27.4 from `go1.27.4.src.tar.gz` (`make.bash`, bootstrap
  1.26.12) builds in the container.
* Measured: a build from the tarball with no `.git` gives `rungvx
  (devel)`. In a git tree of the commit with the patches, `go build
  -buildvcs=true` gives `rungvx v0.37.10002026120700+dirty` and `commit
  199c1285... modified`.
* Measured: `go mod vendor` gives 134 modules (6.8 MB xz); the link has
  15 modules (Apache-2.0, BSD-3-Clause, MIT; no copyleft).
* Measured: gVisor builds for amd64 and arm64 only (a cross build for
  arm64 passes; riscv64, 386, ppc64le and s390x stop at
  `pkg/sentry/hostcpu`: "missing function body").
* Measured: systrap needs no user namespace. `rungvx run --rm` of an OCI
  image archive (one layer, no registry) runs as root, as `nobody`, and
  as root in a user namespace with `max_user_namespaces` 0. The hints of
  `rungvx` for a refusal of systrap name AppArmor or
  `kernel.yama.ptrace_scope`.
* Not measured: the build of arm64 (no qemu-aarch64 in binfmt_misc of
  this session; `scripts/binfmt.sh` has no target aarch64; the runner
  of arm64 is native), the skip on the hints of AppArmor and ptrace, and
  the behaviour of the patches (TUN, inotify, netlink, console) in a
  guest.

## Approach

1. A new package gvx from the pinned tag, with the five patches in
   its directory patches (each with its upstream issue and a reproducer),
   and the program `rungvx`.
2. The build fails when a patch does not apply. A patch goes out when
   its upstream issue closes and the tag holds the fix.
3. `check.sh`: `rungvx version`; a run as a user where the runner
   permits it.

## Decision

* 2026-12-10 (the lead): build only the patched program, named `rungvx`.
  `README.md` and `pkg.toml` list each patch with its upstream issue.
* 2026-12-10: `pkgs/gvx`, hosts amd64 and arm64. `[[dep]] go` is
  `go1.27.4.src.tar.gz` by its SHA-256; the build makes the toolchain
  with `make.bash` (the dep cache keeps it) and sets
  `GOTOOLCHAIN=local`.
* 2026-12-10: the build puts the `.git` of the tag into the tree of the
  tarball and fails when the tree is not a clean checkout of the commit.
  `rungvx version` then gives the tag, the commit and `+dirty`.
* 2026-12-10: the Go modules: `go mod download` (go.sum and the checksum
  database), `go mod verify`, `go mod vendor`; the build is offline with
  `-mod=vendor`. `vendor/` is the source asset
  `gvx-VERSION-vendor.tar.xz` (`extra-sources`).
* 2026-12-10: `check.sh` runs the `rungvx` of the archive as the guest of
  an OCI image archive (no network), and a second sandbox with
  `--link-socket` on a Unix socket of a test. A sandbox skips only under
  qemu-user or on the exact hint of `rungvx` for AppArmor or
  `kernel.yama.ptrace_scope`.
* 2026-12-10: the catalog has `rungvx`, state `recipe`, until a run of
  `release.yml` publishes `gvx-0.37.10002026120700`.
* 2026-12-10: the release is published. The catalog has `rungvx`, state
  `published`.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh gvx 0.37.10002026120700 amd64 OUT/gvx
CHECK_STATIC=PATH sh pkgs/gvx/check.sh OUT/gvx/dist 0.37.10002026120700 amd64
```

## Done

2026-12-10. The release `gvx-0.37.10002026120700` is published (run on
`main` 48556652310, run on the tag 48563424796) for amd64 and arm64.
`sh scripts/verify-release.sh gvx-0.37.10002026120700 DIR` gives 0
faults: sums pass, digest pass, bundle pass, index pass; amd64 and arm64
static pass, bare pass, check untested (not run). The catalog has
`rungvx` as published; `scripts/catalog.py check --releases` gives 0
faults.

Not measured: the five patches (TUN, inotify, netlink, console, link
socket) inside a guest; the arm64 sandbox runs only in CI.

# T-033: A patched static Tailscale with DERP over WebSocket for each region, rebuilt on each release of upstream (GitHub #34)

**Source:** GitHub #34
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** L
**Status:** done

## Problem

The stock Tailscale has a queue of 32 packets for DERP, compiles the
WebSocket client of DERP only with a debug tag on Linux and macOS, and
closes a WebSocket DERP connection on each rebind
(tailscale/tailscale#22589). On a lossy path of 280 ms this gives about
1 Mbit/s. GitHub #34 asks for a package `tailscale-ws` from the tag of
upstream with a queue of patches (P1 to P9), for linux amd64 and arm64
(`tailscaled`, `tailscale`, `derper`) and windows amd64, rebuilt on
each release of upstream.

## Premise

* Read: GitHub #34 (author of the team). P1, P3 and P4 have
  measurements; P3 has a diff against v1.106.4. P2, P5 and P6 are
  small. P7, P8 and P9 are larger and start as a canary.
* `pkgs/tailscale` is a mirror of the stock binaries and stays.
* Measured 2026-12-10: v1.106.4 is the latest stable tag (commit
  `495fc46e0376ace00c2c941cafd9d43a7be01e73`). Its `go.mod` asks for go
  1.27.4; Alpine 3.24 has Go 1.26.12. `git archive` of a tag with
  `gzip -n` gives the bytes of the tarball of GitHub (v1.106.3: the pin
  of `pkgs/tailscale`).
* Measured: on v1.106.4, a DERP connection over WebSocket reports no
  local address (`derphttp.Client.LocalAddr` gives "client not
  connected"), and `maybeCloseDERPsOnRebind` closes it. The tests of P3
  and P6 fail on v1.106.4 and pass with the patches.
* Measured: Go 1.27.4 cross-builds `tailscaled`, `tailscale` and
  `derper` of the patched tree for amd64, arm64, 386, arm (6, 7),
  riscv64, ppc64le, s390x, loong64 and windows amd64.
* Measured 2026-12-10, local container build of amd64: the patches
  apply, `TestRelayPatchP1` to `P6` pass, `--version` gives `1.106.4`
  and `1.106.4-t495fc46e0-gc38f5109d`, `check.sh` passes (check-static,
  a start of `tailscaled` in userspace mode, `scripts/pkg.py linked`).
  105 modules are in the links: Apache-2.0, BSD-3-Clause, MIT,
  BSD-2-Clause, ISC and `FTL OR GPL-2.0-or-later`.
* Measured 2026-12-10: `scripts/bump-tailscale-ws.py` gives exit 10
  against upstream. On a copy of `pkg.toml` set to v1.106.3 and Go
  1.27.3, it gives exit 0 and the pins of v1.106.4 and Go 1.27.4 of
  `pkg.toml` (the signature of Go passes, each patch applies); with a
  changed context line in P3, it gives exit 20 and writes no file. With
  P6 two times in the queue, it gives exit 21 (the reverse check
  excludes the files that the patch creates).
* Measured 2026-12-10: netcheck of upstream applies a forced preferred
  region only with a latency sample or recent DERP traffic. A
  WebSocket-only region (no STUN) has neither before the first home
  change. The P5 subtest `ws-region-no-sample` gives the home region 1,
  not 901, without the fix of P5.
* Measured 2026-12-10: `go mod vendor` with no `tool` directive gives a
  vendor asset of 59,773,584 bytes (before: 63,715,436; 546 modules in
  `modules.txt` in both). The large part is the gokrazy modules (kernel
  and firmware images, 169 MB of 342 MB of `vendor/`): with no package of
  `gokrazy/tsapp*`, `gokrazy/natlabapp*`, `gokrazy/gokrazy_test.go` and
  `tstest/natlab/vmtest`, the vendor asset is 14,320,808 bytes, and the
  three Linux binaries are the same bytes (applied, the lead,
  2026-12-10).
* Measured 2026-12-10: Alpine 3.24 and edge have no package `nsis`.
  NSIS 3.11 builds from its source in the build image (scons, i686
  MinGW, GNU libiconv; the iconv of musl refuses `CP1252//TRANSLIT`).
  With `SOURCE_DATE_EPOCH`, two builds give the same stubs and plug-ins;
  two compiles give the same installer. Alpine 3.24 has `wine` (418 MiB);
  the build image has no wine.
* Measured 2026-12-10, local container builds of windows-amd64 and
  amd64: `tailscaled.exe` and `tailscale.exe` import only `kernel32.dll`
  and have no certificate table; the installer (zlib stub, i386) imports
  only system DLLs. The zip is 17,499,238 bytes, the installer
  17,652,103 bytes. `check.sh` passes on both hosts; `scripts/assemble.sh`
  of amd64 and windows-amd64 passes (the same source on both, no bare
  asset of a `.exe`).
* Measured 2026-12-10: `tailscale-ws-1.106.4` (linux-amd64 and
  linux-arm64) is published (run on `main` 48556646446, run on the tag
  48563458585). `sh scripts/verify-release.sh tailscale-ws-1.106.4 DIR`
  gives 0 faults: sums pass, digest pass, bundle pass, index pass; amd64
  and arm64 static pass, bare pass, check untested (not run). The catalog
  has `tailscale-ws` as published.
* Measured 2026-12-10, local container builds of the release 1.106.4.1
  (`scripts/build.sh`, qemu-user 11.1.3 of `scripts/binfmt.sh` in
  binfmt_misc): i686 (native, linux/386, 465 s) and the hosts of
  `build.cross` armv7, armv6, riscv64, ppc64le, s390x and loongarch64
  (the Go cross build in the container of amd64, 353 to 398 s each; the
  tests of the patches pass for amd64 and compile with `go test -c` for
  the host) pass, and `check.sh` passes on each of the seven hosts
  (check-static, `--version`, the start of `tailscaled` in userspace
  mode under qemu-user, the scratch container, `scripts/pkg.py linked`).
  armv6 runs with `QEMU_CPU=arm1176`.
* Measured 2026-12-10: the release `tailscale-ws-1.106.4.1` is published
  (see `## Done`).
* Not measured: the installer on a real Windows, the throughput of the
  binaries against a live derper, and the first run of the scheduled
  publish on GitHub.

## Approach

1. A new package tailscale-ws from the pinned tag, `-tags
   ts_debug_websockets`, with P1, P3, P4 first, then P2, P5 and P6, each
   a `git format-patch` file with its reason and a test.
2. Each behaviour change other than P3 and P4 is off until its knob
   turns it on. No region, host or tailnet is compiled in.
3. windows-amd64 (`tailscaled.exe`, `tailscale.exe`) with the installer;
   a check of the PE file replaces `check-static.sh` (the owner,
   2026-12-10).
4. A scheduled workflow polls the tags of upstream and publishes when
   each check passes (the owner, 2026-12-10). Sigstore only. State
   2026-12-10: done in the recipe (`tailscale-ws-upstream.yml`,
   `scripts/bump-tailscale-ws.py`); not run on GitHub yet.

## Decision

* 2026-12-10: step 1 (Linux, P1 to P6). `pkgs/tailscale-ws` builds Go
  1.27.4 from its signed source (a `[[dep]]`) with the Go of Alpine as
  the bootstrap toolchain, applies `patches/` with `git apply` (a patch
  that does not apply stops the build), runs `go mod vendor` and `go
  mod verify`, runs `TestRelayPatch*` of the packages that the patches
  change, and builds from `vendor/` with `CGO_ENABLED=0`, `-trimpath`,
  `-buildvcs=false` and the tag `ts_debug_websockets`. The version
  comes from `cmd/mkversion` of upstream: short `1.106.4`, long
  `1.106.4-t495fc46e0-gQUEUE`; `QUEUE` is the git tree ID of `patches/`.
  The source assets add the vendor tree (the source of each module).
  Knobs: `TS_DERP_WS_REGIONS` (empty), `TS_DERP_WRITE_QUEUE_DEPTH`
  (256), `TS_PREFER_DERP_REGION` (unset).
* 2026-12-10: step 4 (the scheduled publish). `tailscale-ws-upstream.yml`
  runs each 6 hours and on a dispatch. `scripts/bump-tailscale-ws.py`
  reads `releases/latest` of upstream (a stable tag: `vX.Y.Z`, even `Y`,
  no prerelease), gets the commit (the peeled tag), the SHA-256 of the
  tarball, and the `go` line of `go.mod`; on a new Go, the SHA-256 of
  go.dev and the signature by the key of `keys/`. It applies each patch
  in order and writes `pkg.toml` (and the catalog of a published tool)
  by an atomic rename. Exit 0 bumped, 10 no new tag, 20 a patch does not
  apply, 21 upstream has a patch, 1 another fault. On 0 the workflow runs
  the checks with no network, pushes the bump to `main` with
  `github.token`, and starts `release.yml` with `dry_run: false`; the
  build, `check.sh` and the tests of the patches decide the publish. On
  20 or 21 it opens or updates one issue and ships nothing. It stops
  while a run of `release.yml` for `tailscale-ws` is queued or running
  (`docs/maintenance.md`, "The scheduled publish of tailscale-ws").
* 2026-12-10: P5 also selects the region of `TS_PREFER_DERP_REGION`
  with no latency sample, when the region is in the DERP map and can
  serve DERP (`net/netcheck`, `forceWithNoSample`). A region of `tailscale
  debug force-prefer-derp` keeps the rule of upstream. `go mod vendor`
  runs with a copy of `go.mod` with no `tool` directive, in a copy of the
  tree with no gokrazy appliance (`VENDOR_SKIP`). The build reads
  `vendor/` with `GOPROXY=off`; each module of `go version -m` of each
  program must be in `vendor/modules.txt`.
* 2026-12-10: step 3 (Windows amd64). The pseudo-host `windows-amd64`
  of `scripts/pkg.py` builds in the container of amd64; only a package
  that lists it gets it. Its assets are
  `NAME-RELEASE-windows-amd64.{zip,linked.txt,components.txt}` and
  `NAME-RELEASE-windows-amd64-setup.exe`: no archive, no bare asset, no
  image (`scripts/pkg.py image-hosts`, `platforms`). `scripts/check-pe.py`
  replaces `check-static.sh`. `wintun.dll` 0.14.1 is a `[[dep]]` pinned by
  SHA-256 and ships unmodified. The installer is NSIS 3.11 (a `[[dep]]`,
  from its source) with the zlib stub: an overlay of the stock Tailscale
  that keeps the stock files as `.prev` and writes a knob only when the
  command line gives it. The first Windows release is
  `tailscale-ws-1.106.4.1` (the lead).
* Next steps: the first scheduled run on GitHub; then P7, P8 and P9 as a
  canary.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh tailscale-ws 1.106.4 amd64 OUT/tailscale-ws
CHECK_STATIC=PATH/check-static.sh sh pkgs/tailscale-ws/check.sh OUT/tailscale-ws/dist 1.106.4 amd64
sh scripts/build.sh tailscale-ws 1.106.4 windows-amd64 OUT/win
CHECK_STATIC=PATH/check-static.sh sh pkgs/tailscale-ws/check.sh OUT/win/dist 1.106.4 windows-amd64
python3 -I scripts/bump_tailscale_ws_test.py
python3 -I scripts/bump-tailscale-ws.py --dry-run   # exit 10 while v1.106.4 is the latest tag
actionlint .github/workflows/tailscale-ws-upstream.yml
```

## Done

2026-12-10. Steps 1 to 4 of the Approach are done: the Linux build with P1
to P6, windows-amd64 with the installer, and the scheduled publish in the
recipe (`tailscale-ws-upstream.yml`, `scripts/bump-tailscale-ws.py`).

The release `tailscale-ws-1.106.4.1` is published at commit
`5884095fcb6d3c6d9b0f5802810e0558b6b45423`: run on `main` 48582525732, run
on the tag 48584395134 (success). It has nine Linux hosts (amd64, arm64,
i686, armv7, armv6, riscv64, ppc64le, s390x, loongarch64) and
windows-amd64 (a zip and an NSIS setup.exe). It supersedes
`tailscale-ws-1.106.4`.

`sh scripts/verify-release.sh tailscale-ws-1.106.4.1 DIR` gives 0 faults
for 73 assets: sums pass, digest pass, bundle pass, index pass. Each of
the ten hosts: static pass (windows-amd64: `scripts/check-pe.py` on 2 PE
files), bare pass, check untested (`--run-checks` not run; the step Check
of the run on `main` ran `check.sh` on each host). `python3 -I
scripts/catalog.py check --releases FILE` gives 123 tools, 0 faults, and
the catalog has `tailscale-ws` at `tailscale-ws-1.106.4.1`.

Not measured: the installer on a real Windows, the throughput against a
live derper, and the first real run of the scheduled publish. The release
has a Sigstore bundle and no Authenticode signature, so SmartScreen can
warn on the installer. P7, P8 and P9 are not part of this entry.

# T-034: The relay between static-pkgs and the sibling projects of PodUtils (GitHub #35)

**Source:** GitHub #35
**Category:** chore
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** partial

## Problem

The sibling projects of PodUtils pin the releases of static-pkgs and
send asks by COORD issues. They need one place that lists the new
releases to pin, the open asks of static-pkgs to them, and where they
answer.

## Premise

* GitHub #35 (COORD-012, to all) is that place (the owner, 2026-12-10, "Questions"). #28
  lists the issues of the siblings that concern static-pkgs; #35 lists
  what static-pkgs gives and asks.
* The questions of the lead to the owner go to the chat of the session,
  not to #35.

## Approach

1. The lead amends the body of #35 when a release, a COORD issue or an
   answer changes.
2. A sibling answers by a comment or by a COORD issue in its own
   repository. The lead acts only on a member of the team.
3. This entry stays `partial` while the relay is in use.

## Prove

```sh
pod-todo check
```

# T-039: The installer of tailscale-ws keeps stale stock files

**Source:** T-033 (the review of the Windows step, 2026-12-10)
**Category:** defect
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** done

## Problem

The NSIS installer of tailscale-ws keeps the stock `tailscaled.exe`,
`tailscale.exe` and `wintun.dll` as `NAME.prev` once only. When the MSI
of upstream updates Tailscale after the overlay, `NAME.prev` holds older
stock files, and the uninstaller puts the older version back. When the
user runs the installer again over a newer stock Tailscale, the newer
stock files are lost.

## Premise

* Read: `pkgs/tailscale-ws/installer.nsi` (the review of 2026-12-10).
* Not measured: the installer on a real Windows.
* Measured 2026-12-10: the installer of `tailscale-ws-1.106.4.1` runs
  under wine-11.0 of Alpine (WoW64) in silent mode with `/D=C:\tsw`
  (the last argument) in less than 1 s. The prefix has no service
  `Tailscale`: `net start` fails and the exit code is 3. With a fake
  stock Tailscale, an update of it (new files) and a second install
  keep the old `NAME.prev` (the defect).
* Measured: `tailscaled.exe` and `tailscale.exe` of tailscale-ws have
  no version resource; `wintun.dll` has one. A compare of versions
  cannot identify the files of the overlay.

## Approach

1. At install: when the installed `tailscaled.exe` is not the file of
   this package (compare with the hash or the version string of the
   overlay), refresh each `NAME.prev`.
2. At uninstall: when the installed files are not the files of the
   overlay (the MSI replaced them), keep them and delete `NAME.prev`.

## Decision

* 2026-12-10: the installer writes the manifest
  `$INSTDIR\tailscale-ws-overlay.txt`: one line `NAME SIZE TIMEHIGH
  TIMELOW` for each copied file (`FileSeek` and `GetFileTime`, NSIS
  instructions with no plug-in). A file is the file of the overlay only
  when its size and its last write time agree with its line. Install: a
  stock file replaces `NAME.prev`; a file of the overlay keeps it. With
  no manifest and a `NAME.prev` (`1.106.4.1`), `NAME.prev` stays. The
  installer deletes the manifest before the copy and writes it after.
  Uninstall: `NAME.prev` goes back when `NAME` is the file of the
  overlay (or no manifest, or no `NAME`); else `NAME` stays and
  `NAME.prev` is deleted. The first error gives the exit code (new
  exit code 6: the manifest cannot be written). `check-installer.sh`
  tests eight cases under wine; `check-windows.sh` runs it.

## Prove

```sh
sh scripts/build.sh tailscale-ws 1.106.4.2 windows-amd64 OUT/tsw
sh pkgs/tailscale-ws/check.sh OUT/tsw/dist 1.106.4.2 windows-amd64
```

## Done

2026-12-10. The build of windows-amd64 passes (125 s with the warm
cache). The check passes in 65 s (50 s before): "check: installer: 8
cases under wine pass" (wine-11.0 of Alpine in a container of
`build.image`, about 16 s for the eight cases): no stock Tailscale; the
first install; a bad knob value; a reinstall over the overlay; a
reinstall over a newer stock Tailscale; an uninstall; an uninstall after
an update of the stock Tailscale; a reinstall with no manifest. The same
test on the installer of `1.106.4.1` (with no check of the manifest)
fails at "reinstall over a newer stock Tailscale: tailscaled.exe.prev is
not the stock file 2". Not measured: a real Windows, a real service
`Tailscale`, and an update by the MSI of upstream; the release
`tailscale-ws-1.106.4.2`.

2026-12-10. The release `tailscale-ws-1.106.4.2` is published (nine Linux
hosts and windows-amd64). The dry run is 48589426096, the run on `main`
is 48592657678, and the run on the tag is 48595108619 (success).
`sh scripts/verify-release.sh tailscale-ws-1.106.4.2 DIR` passes for the
release (sums, digest, bundle, index) and for each of the ten hosts
(static: pass, bare: pass), with 0 faults. The catalog check passes with
the releases of the repository (123 tools, 0 faults). The installer of
`1.106.4.1` has no manifest, so its `NAME.prev` stays.

# T-040: A static ntfs-3g with ntfsprogs (GitHub #42)

**Source:** GitHub #42
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

Hosts with no root, no KVM, no loop and no nbd device (Colab and
similar) need to put files into a Windows disk image before its first
boot and read logs out of it. Ubuntu apt was the only source of
`ntfs-3g`, `ntfscp`, `ntfscat`, `ntfsls`, `ntfsinfo`, `ntfsfix` and
`mkntfs`.

## Premise

* Read: GitHub #42 (author of the team). The latest release of
  tuxera/ntfs-3g is 2026.11.30 (light tag, commit
  `76c5f3de5103c50889c7ad1709bb423139489eba`), GPL-2.0-or-later; its
  internal FUSE (libfuse-lite) is LGPLv2. Upstream signs no tarball and
  no tag (tuxera.com has no `.asc` or `.sig`): the pin is the SHA-256 of
  the notes of the release, and each file of the commit is in the
  tarball with the same bytes.
* Measured (2026-12-10, the container of static-pkgs): the build with
  `--with-fuse=internal --enable-ntfsprogs --enable-extras
  --enable-quarantined` and `-all-static` gives 25 static programs. The
  link has no copyleft input but NTFS-3G itself (`linked.txt`: ntfs-3g,
  musl, the runtime of GCC). `ntfs-3g.probe`, `ntfsck`,
  `ntfsdump_logfile` and `ntfsusermap` have no option for the version
  (`patches/version.patch` adds `--version`).
* Measured: the internal FUSE runs mount(2) itself and no `fusermount`.
  As a user, `/dev/fuse` mode 0600 gives `Permission denied`; mode 0666
  gives `mount failed: Operation not permitted`. In `unshare -r -m`,
  mount(2) passes, but upstream stops on `setgroups` (EPERM) and
  unmounts; `patches/userns-setgroups.patch` lets the mount stay.
* Measured (2026-12-10): the dry run 48618228758 failed on each host:
  tuxera.com gives HTTP 403 to the runners of GitHub, and the GitHub
  release 2026.11.30 has no asset. The distfiles mirror of Gentoo
  (`distfiles.gentoo.org/distfiles/34/`), the lookaside of Fedora and
  `ntfs-3g_2026.11.30.orig.tar.gz` of Debian serve the same bytes
  (SHA-256 `ef7162b8...ded43`) to the host of the session. Through
  fetch.web.pkgforge.dev, Gentoo gives the same bytes and Fedora gives
  a bot check (Anubis).
* Not measured: arm64, armv7, armv6, ppc64le, s390x, loongarch64 (no
  qemu-user entry for them on the host of the session); the run of
  `release.yml`.

## Approach

1. A new package ntfs-3g from the pinned source, with ntfsprogs, no
   setuid bit, the nine hosts.
2. `check.sh`: `mkntfs -Q -F` on a 64 MiB file, `ntfscp` a file in,
   `ntfscat` it back, compare; `ntfsls`, `ntfsinfo`, `ntfslabel`,
   `ntfsfix -n`, `ntfsresize --info`, `ntfsclone`, `ntfscmp`; with
   `/dev/fuse`, a mount as a user in a user namespace and a mount as
   root, a write, an unmount and `ntfsfix -n`.
3. The README says what each program needs at run time.

## Decision

* 2026-12-10: the recipe `pkgs/ntfs-3g` (NTFS-3G 2026.11.30) builds
  and its check passes on amd64, i686 and riscv64 (emulated). No
  `ntfsdecrypt`: it needs GnuTLS, libgcrypt, nettle, GMP and
  libgpg-error (five more pinned sources) for one program. The catalog
  has the state `published` (2026-12-11).
* 2026-12-10: the tarball comes from the distfiles mirror of Gentoo
  (the same SHA-256 as tuxera.com). `get` of `scripts/pkglib2.sh` tries
  more URLs for GNU only, so `[source]` has one URL: tuxera.com is not
  in it.
* 2026-12-11: each mount has bounds (`timeout`), as in T-042. The trap
  kills `ntfs-3g` and unmounts before it removes the work directory.
  The mount in a user namespace also has a new PID namespace (`unshare
  -p -f --kill-child`): the timeout kills each process in it. On s390x
  (big-endian, qemu-user) the check skips each mount
  (`ck_fuse_foreign`, T-042): the kernel refuses the FUSE answers.
  Measured on s390x with no skip: `cp` into the mount stops; the bound
  ends the check in 61 s as root and in 122 s in a user namespace, with
  no mount and no process left. `pkill -f` has no `^`: under binfmt_misc
  the command line starts with the path of qemu-user.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh ntfs-3g 2026.11.30 amd64 OUT/ntfs-3g
CHECK_STATIC=PATH/check-static.sh sh pkgs/ntfs-3g/check.sh OUT/ntfs-3g/dist 2026.11.30 amd64
```

## Done

2026-12-11. The release `ntfs-3g-2026.11.30` is published: dry run
48681264926, run on `main` 48682123288, run on the tag 48683014294
(success).
Verify: `sh scripts/verify-release.sh --run-checks ntfs-3g-2026.11.30` gives 0 faults.
Release: sums, digest, bundle (`SHA256SUMS.sigstore.json`) and index pass.
The release is not a draft. Each of the nine hosts has static pass and
bare pass.
The check of each host is `skip-env` on this machine: it runs as root,
so it skips the mount as a user in a user namespace. On s390x it skips
each mount (qemu-user does not change the byte order of the FUSE
messages).

Not measured: the check of the mount in a user namespace on the runners
and on a real host; a mount on a real big-endian host; the hosts that
this machine runs only under qemu-user.

# T-041: A static uml-utilities: uml_mconsole, uml_moo and uml_mkcow (GitHub #42)

**Source:** GitHub #42
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

## Problem

A launcher of User-Mode Linux machines checkpoints a machine with
`uml_mconsole` (`stop`, `go`, `sysrq s`) and merges a COW file with
`uml_moo`. Only Ubuntu apt had them.

## Premise

* Read: GitHub #42. Upstream `uml_utilities_20070815` has no newer
  release; Debian carries patches (20070815.4). `mconsole/`, `moo/` and
  `uml_mkcow` are small C with no dependency.
* GitHub #42 asks for one home: podos owns the UML kernels
  (PodUtils/podos#46). static-pkgs builds the static tools of PodUtils
  (AGENTS.md section 1), so static-pkgs takes it. podos can still ship
  a client of its own.
* Measured 2026-12-10: the tarball of user-mode-linux.sourceforge.net
  is 50159 bytes, SHA-256 `f815f591...b69b60e`, no signature. The Debian
  orig tarball 20070815.4 is a repack (other Makefiles, another tunctl).
  Debian 20070815.4-2.1 has two patches: `fix-build-gcc14-2.patch`
  (`moo/cow_sys.h`) and `fix-build-gcc14.patch` (`umlfs/` only).
* Measured: with GCC 15.2 of alpine:3.24.4, `moo/` and `tunctl/` build
  as they are; `uml_switch/` stops on an implicit declaration of
  `memcpy` and `strcmp`; `mconsole/` needs readline (GPL-3.0-or-later,
  not compatible with GPL-2.0-only).
* Measured: on s390x (qemu-user), `uml_moo` of 20070815 takes a sector
  that the COW bitmap marks from the backing file: it reads the bitmap
  as `unsigned long` words, the UML kernel reads bytes.
* Measured: AddressSanitizer finds three overflows in `uml_mconsole`
  (a machine name of 11 or more characters, the `%128[` of sscanf, a
  command of spaces only).

## Approach

1. A new package uml-utilities from the pinned tarball and the patches
   of Debian (each with its reason), the nine hosts.
2. `check.sh`: `uml_mkcow` on a small backing file, `uml_moo -b` merge,
   compare; `uml_mconsole` against a fake mconsole server (a unix
   datagram socket that answers `version`).

## Decision

* `pkgs/uml-utilities`: the tarball of upstream (a source with no tag),
  `fix-build-gcc14-2.patch` of the Debian tarball (a pinned `[[dep]]`
  from snapshot.debian.org), and five local patches (no readline,
  `string.h`, `-V`/`--version`, the bitmap in bytes, the bounds). Each
  patch file has its reason and a reproducer.
* Programs: `uml_mconsole`, `uml_moo`, `uml_mkcow`, `tunctl`,
  `uml_switch`. Not `uml_net` (setuid by design) and not the other
  directories.
* `check.sh` with `umltest.py`: COW write and merge (`-b`, `-d -b`),
  a fake mconsole socket (byte order of the host), three ports on
  `uml_switch`, `tunctl` in `unshare -rn`.
* Built and checked 2026-12-10: amd64, i686, riscv64 and s390x
  (qemu-user). The other five hosts are not built locally.
* 2026-12-11: released (`release.yml`, the nine hosts).

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh uml-utilities 20070815 amd64 OUT/uml-utilities
CHECK_STATIC=PATH sh pkgs/uml-utilities/check.sh OUT/uml-utilities/dist 20070815 amd64
```

## Done

2026-12-11. The release `uml-utilities-20070815` is published: dry run
48618237297, run on `main` 48678259972, run on the tag 48678707442
(success).
Verify: `sh scripts/verify-release.sh --run-checks uml-utilities-20070815` gives 0 faults.
Release: sums, digest, bundle (`SHA256SUMS.sigstore.json`) and index pass.
The release is not a draft. Each of the nine hosts has static pass and
bare pass.
The check passes on all nine hosts (emulated hosts run under
qemu-user).

Not measured: a run of the tools on a real host of each machine type
(only amd64 is native here); `tunctl` as a user outside a user
namespace.

# T-042: A static nbdfuse, nbdinfo and nbdcopy of libnbd (GitHub #42)

**Source:** GitHub #42
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

## Problem

With no `/dev/nbd*`, `nbdfuse` makes an NBD export (of `qemu-nbd`) a
regular file. Only Ubuntu apt had it.

## Premise

* Read: GitHub #42. libnbd is LGPL-2.1-or-later; `nbdfuse` needs
  libfuse3 (`pkgs/fuse3/fuselib.sh`). podos may replace it with
  `qemu-storage-daemon --export type=fuse` (PodUtils/podos#47).
* Read: `lib/uri.c` of libnbd 1.24.4. With no libxml2,
  `nbd_connect_uri` fails with ENOTSUP for each URI (also
  `nbd+unix://`). Thus `nbdinfo` and `nbdcopy` need libxml2 for an NBD
  server on a socket. GitHub #42 says that only TLS URIs need it: that
  is not correct.
* Measured 2026-12-10: 1.24.4 (2026-10-13) is the latest release of the
  stable branch 1.24. Its signature verifies with the key
  `F7774FB1AD074A7E8C8767EA91738F73E1B768A0` of keyserver.ubuntu.com
  (keys.openpgp.org has no user ID). The tag `v1.24.4` has no signature;
  each file of its commit is in the tarball with the same bytes.
* Measured: no package of `pkgs/` has `qemu-nbd` or `nbdkit`. A server
  of the fixed newstyle protocol in python3 (`nbdserve.py`, 153 lines)
  is sufficient for `nbdinfo`, `nbdcopy`, `nbddump` and `nbdfuse`.
* Measured: the builds of amd64, i686 and riscv64 (emulated) pass, and
  `check.sh` passes on each, with the mount of `nbdfuse` as root (also
  under qemu-user for riscv64). `nbdfuse` is 1.0 to 1.2 MB.
* Measured (2026-12-11): in the dry run 48618246471, the step Check of
  s390x stopped after `nbddump` for 5 hours; the cancel stopped it. The
  other 8 hosts passed. On the host of the session, the same check on
  s390x (qemu-user) stops at `cmp` of the file of the mount. The cause:
  qemu-user copies the messages of `/dev/fuse` with no change, in the
  byte order of the kernel (little-endian). The big-endian `nbdfuse`
  reads FUSE_INIT (104 bytes), and the kernel refuses its answer
  (`fuse: writing device: Invalid argument`). Each access to the mount
  then waits for the answer to FUSE_INIT. A kill of `nbdfuse` ends the
  wait.

## Approach

1. A new package libnbd with `nbdfuse`, `nbdinfo`, `nbdcopy` and
   `nbddump`, libfuse3 and libxml2 as pinned `[[dep]]`s, the nine
   hosts.
2. `check.sh`: serve a file with `nbdserve.py`, read and write it with
   `nbdinfo`, `nbdcopy` and `nbddump`, mount it with `nbdfuse` where
   `/dev/fuse` exists and root (or `sudo -n`) is available, compare.

## Decision

* 2026-12-10: libnbd 1.24.4 from the signed tarball. libxml2 2.15.4
  (MIT, the minimum library with threads) gives NBD URIs. No GnuTLS (no
  `nbds://`). No `nbdsh`, `nbddiscard` and `nbdzero` (Python), no
  `nbdublk` (libublksrv and liburing), no manual pages in the archive.
  The recipe is done; the release is published (2026-12-11).
* 2026-12-11: the mount of `nbdfuse` has bounds: 60 s for the mount,
  60 s for `cmp` and for `umount`, 120 s for `nbdfuse` (`timeout`). A
  timeout is a fault. The trap kills `nbdfuse` and unmounts (`umount
  -l`) before it removes the work directory. `ck_fuse_foreign` of
  `scripts/pkgchecklib.sh` skips the mount for a big-endian program
  under qemu-user (s390x), with the reason.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh libnbd 1.24.4 amd64 OUT/libnbd
CHECK_STATIC=PATH sh pkgs/libnbd/check.sh OUT/libnbd/dist 1.24.4 amd64
```

## Done

2026-12-11. The release `libnbd-1.24.4` is published: dry run
48681270182, run on `main` 48682129566, run on the tag 48682933289
(success).
Verify: `sh scripts/verify-release.sh --run-checks libnbd-1.24.4` gives 0 faults.
Release: sums, digest, bundle (`SHA256SUMS.sigstore.json`) and index pass.
The release is not a draft. Each of the nine hosts has static pass and
bare pass.
The check passes on eight hosts. On s390x it is `skip-env`: qemu-user does
not change the byte order of the FUSE messages, so the mount of `nbdfuse`
is skipped.

The native check of the published archives is
`pkgs/libnbd/check.sh --interop LIBNBD_BIN NTFS_BIN`. It uses the file
plugin of nbdkit and the FUSE helper as a user. It checks a write to an
NTFS disk, the bytes after unmount and the refusal of a read-only write.

Not measured by the release run: `nbdfuse` as a user (it needs `/dev/fuse` and root or
`fusermount3`); the s390x FUSE mount; the hosts that this machine runs
only under qemu-user.

# T-043: A static criu, if feasible (GitHub #42)

**Source:** GitHub #42
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

## Problem

A research step: checkpoint and restore a User-Mode Linux machine in
seccomp mode with criu.

## Premise

* Read: GitHub #42 (author of the team). criu cannot dump a ptraced
  task: only a UML machine in seccomp mode is a candidate.
* Read: criu v4.3.1 (2026-11-12, the tag object of Andrei Vagin with no
  signature, the commit `3ce556b7e8291c1bfdca974962f6282d7802b69f`) is
  the latest release. Upstream publishes no tarball: the archive of
  GitHub of the tag has the same bytes as `git archive | gzip -n`
  (SHA-256 `76656dc2...2de2`). COPYING: GPL-2.0-only, `lib/` is
  LGPL-2.1-only, `images/` is MIT. The ports: x86 (x86_64 only), arm
  (armv6, armv7), aarch64, ppc64 (little endian only), s390, mips,
  loongarch64, riscv64.
* Read: Alpine aports `testing/criu` 4.2 (aports commit `9d055060`):
  `arch="x86_64"`, two patches `lfs64.patch` and `lfs64-test.patch`
  that change `off64_t` and `struct rlimit64` to the plain types for
  musl 1.2.4.
* Measured (2026-12-10, `alpine:3.24.4`): `-D_LARGEFILE64_SOURCE` in
  `USERCFLAGS` replaces the patches of Alpine. `make criu` with
  `LDFLAGS=-static` links a static-pie `criu` (1.9 MB stripped) with
  protobuf-c 1.5.2, libnl 3.12.0, libnet 1.3, libuuid of util-linux
  2.42.4 and LZ4 1.11.1 (pinned `[[dep]]`; libcap 2.78 gives the header
  `sys/capability.h` only). `protoc` and `protoc-gen-c` of Alpine
  (`protobuf-c-compiler`) are tools of the build. libnl needs bison and
  flex; the syscall tables of compel need perl on each port but x86.
* Measured, amd64: `criu --version` gives `Version: 4.3.1`.
  `scripts/pkg.py linked`: 0 faults. As root on a 6.18 kernel:
  `criu check` gives "Looks good." (exit 0); `criu check --all` gives
  exit 1 (no dirty tracking, no autofs, no statmount by fd, no
  libnftables); `criu dump` of a sleeping process and `criu restore -d`
  pass, with the same PID.
* Measured, riscv64 (qemu-user): the build passes; `criu --version`
  passes; `check.sh` skips check, dump and restore (qemu-user has no
  ptrace).
* Measured, i686: the build fails. compel/plugins/std/log.c "right shift
  count >= width of type", infect.c "format '%lx' expects ... uint64_t",
  sigframe.h "the register 'r11' cannot be clobbered": the x86 port is
  x86_64 only (`-DCONFIG_X86_64`). A 64-bit kernel runs the amd64 asset.
* Measured, arm64 (qemu-aarch64 on this runner; a native runner of
  `release.yml`): the build passes; `criu --version` passes; as root,
  `criu check` stops at "kerndat_has_ptrace_get_rseq_conf failed" (no
  ptrace in qemu-user), and `check.sh` records the end of `dump.log` and
  skips the restore. armv7 (qemu-arm): the build passes with
  `-static -no-pie` (the static-pie link stops at "read-only segment has
  dynamic relocations"); `check.sh` passes and skips check, dump and
  restore. armv6 (qemu-arm, 2026-12-11): the same as armv7.
* Measured (2026-12-11), amd64 again after the rebase on `main`: the
  same SHA-256 of `criu-4.3.1-linux-amd64.tar.gz` (`883180e9...bbbc`)
  as the build of 2026-12-10; `check.sh` passes with the dump and the
  restore.
* Measured, ppc64le: the build fails. First,
  `include/common/compiler.h` defines `__always_inline` with the
  attribute `always_inline`, then `always_inline` as `__always_inline`:
  with musl (no `__always_inline` in `sys/cdefs.h`) GCC sees the
  attribute `__always_inline` ("attribute directive ignored",
  `-Werror`). With a patch for that, compel/arch/ppc64 stops at
  "'NFPREG' undeclared", "unknown type name '__vector128'" and
  "conflicting types for 'elf_vrreg_t'" (`sys/user.h` of musl against
  `asm/elf.h`): the port uses the ucontext types of glibc.
* Measured (2026-12-11), s390x (qemu-s390x): the build fails in
  compel/plugins/std/infect.c: "conflicting types for '__vector128'"
  (`asm/types.h` of the kernel declares it) and "unknown type name
  '_sigregs'" (the `signal.h` of glibc declares it, the one of musl does
  not).
* Measured (2026-12-11), loongarch64 (qemu-loongarch64): the build
  fails in compel/plugins/std/infect.c: "redefinition of struct or union
  'struct ucontext'" (`bits/signal.h` of musl declares it).
* Not measured: a checkpoint of a UML machine in seccomp mode; criu
  under the AppArmor profiles of the sandboxes of GitHub #42.

## Approach

1. Done: the recipe, `check.sh`, the README, the catalog (`recipe`).
2. Done: the release `criu-4.3.1` by `release.yml`; the catalog state
   is `published`.
3. Open: a test of a UML machine in seccomp mode with the release
   (podos owns the UML kernels).

## Decision

* A new package `pkgs/criu` (criu 4.3.1): the program only, no crit, no
  libcriu, no plugins (a static program cannot `dlopen` one), no
  GnuTLS, no libnftables, no libbsd. Hosts: amd64, arm64, armv7, armv6
  and riscv64; no i686, ppc64le, s390x or loongarch64 (above). A port of
  compel to musl for these hosts is not in this recipe: no consumer asks
  for them. User-Mode Linux runs on x86 only: GitHub #42 needs amd64.
* `check.sh`: `criu --version`; as root on a native host the output of
  `criu check` and `criu check --all` (exit 1 is not a fault, a signal
  is), a dump and a restore of a sleeping process. A refused dump records
  the end of `dump.log` and skips the restore.

## Prove

```sh
python3 -I scripts/pkg.py check
sh scripts/build.sh criu 4.3.1 amd64 OUT/criu
CHECK_STATIC=PATH sh pkgs/criu/check.sh OUT/criu/dist 4.3.1 amd64
```

## Done

2026-12-11. The release `criu-4.3.1` is published: dry run 48688222851,
run on `main` 48692291887, run on the tag 48693214938 (success).
Verify: `sh scripts/verify-release.sh --run-checks criu-4.3.1` gives 0 faults.
Release: sums, digest, bundle (`SHA256SUMS.sigstore.json`) and index pass.
Each of the five hosts (amd64, arm64, armv7, armv6, riscv64) has static
pass and bare pass. The check passes on amd64 (`criu check`, a dump and a
restore as root). The check is `skip-env` on arm64, armv7, armv6 and
riscv64: qemu-user has no ptrace, so `criu check`, the dump and the
restore are skipped (on arm64 the dump is refused, and the check records
the end of `dump.log`).
The catalog state of `criu` is `published`.

Not measured: a checkpoint of a UML machine in seccomp mode; criu under
the AppArmor profiles of the sandboxes. i686, ppc64le, s390x and
loongarch64 do not build (see Premise).

# T-044: tailscale-ws P7 to P19: a UDP receive path that keeps up with a capped SO_RCVBUF (GitHub #43)

**Source:** GitHub #43
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** L
**Status:** done

## Problem

A node with no `CAP_NET_ADMIN` cannot force its UDP receive buffer
(`SO_RCVBUFFORCE`) and stays at the default ceiling (416 KiB). On Colab
CPU runtimes, the socket drops WireGuard datagrams in bursts
(`UdpRcvbufErrors`), and inbound traffic over a direct path of 260 to
300 ms stays at 1.4 to 3 MB/s, with any number of TCP streams.
`tailscale-ws-1.106.4.2` does the same as stock: P1 to P6 do not change
the UDP receive of magicsock.

## Premise

* Read: GitHub #43 (author of the team), with its measurements of
  2026-12-10.
* Read: PodUtils/static-pkgs#45 (author of the team, 2026-12-11): P7 to
  P11 of the PR, with its measurements. Lab (headscale, two network
  namespaces, netem RTT 140 ms, receiver unprivileged in userspace
  networking with a socket of 416 KiB, iperf3 10 s, MB/s of the app):
  P1 to P6 4.0 to 4.6 (1 stream) and 2.7 to 3.3 (4 streams), 88 to 876
  RcvbufErrors; the ring alone 5.95 and 3.72; all patches with the
  spread of 8 sockets 23.3 to 24.7 and 41.6 to 97.9, 0 to 60
  RcvbufErrors.
* Read: #45, Google Colab (standard runtime, us-west1, sender a fleet
  host with an uplink of about 880 Mbit/s, direct path, RTT 62 ms,
  128 MiB HTTP PUT): upstream 1.995 to 2.05 MB/s; the patches at their
  defaults 1.96 and 2.03; with the spread of 8 sockets 1.30. Inbound UDP
  to the VM is held at about 16 to 17 Mbit/s for all flows together
  (two flows from two nodes: 0.80 + 0.90 MB/s), with zero RcvbufErrors
  and zero netstack drops: on Colab the socket is not the limit. The
  spread reorders the datagrams across sockets (the sender counted
  thousands of `reord_seen`) and costs a third.
* Measured (2026-12-11, this session): the queue P1 to P13 applies to
  v1.106.4 and gives the same tree as the queue of #45 (with the review
  changes below). `TestRelayPatch*` passes with `-race -count=3`.
  `go vet` passes for linux, windows, darwin, freebsd, openbsd and
  linux/386 (one copied-lock warning of upstream `endpoint_test.go`).
* Measured (2026-12-11, P14 and P15, in one process: two magicsock
  stacks, a DERP server with WebSocket and STUN on 127.0.0.1, a stock
  sender, `TestRelayPatchP14StockSender`): with
  `TS_DERP_WS_FALLBACK=on` on the receiver and home region 900 in
  `TS_DERP_WS_REGIONS`, for 8 s the sender had no direct path, the
  receiver answered no disco ping over UDP (81 pings), and 500 of 500
  data packets arrived over DERP, 0 over UDP. With the knob off, or with
  home region 1: a direct path, 500 of 500 over UDP. With `auto` and a
  window of 10 s (`TestRelayPatchP15AutoStockSender`), the stock sender
  used DERP after 6.5 s and the direct path again after 10.1 s.
  Without the gate, the sender gets a direct path (the test fails).
* Measured (2026-12-11, P16 to P19, this host: 4 vCPU, loopback, no
  netem; `TestRelayPatchP19ReorderProof/tcp` with
  `TS_TEST_REORDER_TCP=1`): two magicsock stacks in one process, real
  sockets, the receiver with SO_RCVBUF 416 KiB, 128 MiB over one TCP
  connection of two gVisor stacks on the TUNs, 4 runs each. Spread off:
  55.3 to 91.8 MB/s (one run 0.9, a stall of the harness), 0.1 to 0.9 %
  of the TCP data segments out of order at the receiver, 150 to 1542
  RcvbufErrors. Spread 8 with no reorder stage: 27.6 to 42.3 MB/s, 36.2
  to 38.5 % out of order, 3585 to 3816 fast retransmits. Spread 8 with
  the stage (hold 500, 1000, 2000, 5000 us): 90.8 to 171.5 MB/s, 0.01 to
  1.03 % out of order, 1 to 9 fast retransmits. With an interleave of
  0 to 2 ms across 4 sockets (`TestRelayPatchP19ReorderProof/stacks`),
  wireguard-go got each counter of 3000 pings in order with the stage,
  and 49 to 93 inversions without it.
* Not measured here: a Colab runtime; the lab of #45; the thresholds of
  `auto` on a shaped path; P16 to P19 on a path with delay (no netem on
  this host).

## Approach

1. A counter of the drops (`SO_RXQ_OVFL`) in the log, and the options
   of each socket (P9).
2. A receive ring in user space and a drain goroutine for each socket
   (P7, P8).
3. A larger netstack TCP receive buffer (P10) and the statistics of a
   forwarded connection (P13).
4. More than one socket for one flow: a classic BPF program of the
   `SO_REUSEPORT` group, and one ring for the sockets of a family (P11,
   P12), off by default.
5. A fallback to the private WebSocket DERP region (#43 item 5, the
   owner after #45): the node does not answer a disco ping over UDP, so
   each peer, also a stock one, sends over DERP (P14, manual); a window
   after a shaped or lossy direct path (P15, `auto`). TCP, never a
   public relay.
6. A reorder stage for the spread (P16 to P19): the datagrams of the
   spread go to wireguard-go in WireGuard counter order across reads,
   with a bounded hold.
7. Each change is a patch of the queue with a test (`TestRelayPatchPn`).

## Decision

* 2026-12-10 (the owner, in the chat of the lead): adopt #45 as the
  implementation, release `tailscale-ws-1.106.4.3`; the lead brings its
  commit onto `main` (no merge on GitHub).
* 2026-12-11: a source file has at most 500 lines, thus P7 of #45 (707
  lines) is P7 (the ring) and P8 (the drain goroutine), and P10 of #45
  (695 lines) is P11 (the sockets and the BPF program) and P12 (the
  shared ring and the sort). P8, P9 and P11 of #45 are P9, P10 and P13.
  `TS_DEBUG_UDP_SPREAD_SOCKETS` stays 0 (off). The test of P4 discards
  the output of the log package (`tstest.PanicOnLog` of another test).
  `build.sh` matches `TestRelayPatchP1` only when a letter follows the
  number (P1 must not match P10 to P13).
* 2026-12-11 (review): P9 logs no socket line on a GOOS other than
  Linux; P10 keeps the upstream buffers on a GOOS other than Linux. On
  Windows, P7 to P12 change nothing.
* 2026-12-11: P14 and P15 (step 5), release `tailscale-ws-1.106.4.4`.
  The knob is `TS_DERP_WS_FALLBACK` (`on`, `auto`; unset or `off` is
  stock, the default). The mechanism: no pong to a disco ping that
  arrives over UDP (direct or through a peer relay), while the home
  DERP region is private (ID 900 or more) and in `TS_DERP_WS_REGIONS`.
  A peer selects a UDP path only after a pong over it, thus a stock
  sender uses DERP. The node keeps its own pings: its sends can stay
  direct (the limit of #45 is inbound). `auto`: 3 of the last 4
  heartbeat pings to the direct path lost, or slower than 2 times the
  base and 30 ms above it, open the gate for 60 s (knobs
  `TS_DERP_WS_FALLBACK_WINDOW`, `_RTT_FACTOR`, `_RTT_MS`, `_BAD`). The
  drops of the socket (P9) are not a signal (zero on Colab). P14 and
  P15 are the same on each GOOS (Windows too).
* Done: the release `tailscale-ws-1.106.4.3` (P1 to P13), published
  2026-12-11: dry run 48685869438, run on `main` 48687838942, run on the
  tag 48688697394 (success). Verify:
  `sh scripts/verify-release.sh --run-checks tailscale-ws-1.106.4.3` gives 0
  faults. Sums, digest, bundle and index pass. Each of the nine Linux hosts
  has static pass, bare pass and check pass. The host windows-amd64 has
  static pass, bare pass and check untested.
* 2026-12-11: P16 to P19 (step 6, "more than one socket for one peer
  pair", the owner 2026-12-10), in `tailscale-ws-1.106.4.4` with P14
  and P15. The reorder stage is in the read of the shared ring of the
  spread, before wireguard-go. For each receiver index it releases the
  transport messages in counter order; it holds a message after a gap
  until the gap fills, for at most `TS_DEBUG_UDP_SPREAD_REORDER_US`
  (1000 us). It holds at most `TS_DEBUG_UDP_SPREAD_REORDER_PKTS` (256)
  messages and 2 KiB for each, and a state for 1024 receiver indexes.
  It drops no message. A counter 8192 below the next one starts the
  receiver index again (a forged counter). Only with the spread
  (Linux, off by default): the default path and Windows do not change.
  Four patches for the 500-line rule: the stage (P16), the bounds
  (P17), the ring and the knobs (P18), the proof (P19).
* Open after the release: a measurement of P14 and P15 on Colab. A
  measurement of the spread with the reorder stage on a path with delay
  (the lab of #45) and on Colab, then a ruling on its default. More than
  one UDP flow for one peer pair at the sender. No owner ask names these
  as work of this entry.

## Prove

```sh
python3 -I scripts/pkg.py check
python3 -I scripts/bump_tailscale_ws_test.py
sh scripts/build.sh tailscale-ws 1.106.4.4 amd64 OUT/tailscale-ws
CHECK_STATIC=PATH/check-static.sh sh pkgs/tailscale-ws/check.sh OUT/tailscale-ws/dist 1.106.4.4 amd64
```

## Done

2026-12-11. The work of GitHub #43 is done for the scope that the owner
chose: #45 as `tailscale-ws-1.106.4.3` (P7 to P13), the WebSocket DERP
fallback (P14, P15) and the reorder across sockets (P16 to P19).
Release `tailscale-ws-1.106.4.3`: dry run 48685869438, run on `main`
48687838942, run on the tag 48688697394 (success). Release
`tailscale-ws-1.106.4.4`: dry run 48695498389, run on `main` 48697053791,
run on the tag 48697895657 (success). Ten hosts.
Verify: `sh scripts/verify-release.sh --run-checks tailscale-ws-1.106.4.3`
and `... tailscale-ws-1.106.4.4` give 0 faults each. For 1.106.4.4:
sums, digest, bundle (`SHA256SUMS.sigstore.json`) and index pass. Each
of the nine Linux hosts (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64) has static pass, bare pass and check pass.
The host windows-amd64 has static pass, bare pass and check untested.
The catalog state of `tailscale-ws` is `published`.

Not measured: a Colab runtime or a path with delay for P14 to P19. The
defaults of the `auto` mode and of the reorder hold come from the numbers
of #45 and a loopback measurement. Whether the spread with the reorder
stage must be on by default waits for a measurement on a path with
delay.
