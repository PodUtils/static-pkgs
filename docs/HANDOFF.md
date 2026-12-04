# Session handoff

## Current state

`static-pkgs` builds each package of `pkgs/` (112 packages) in a
digest-pinned Alpine container and publishes it from `release.yml`. A run
on `main` with `dry_run: false` builds, checks the image, pushes the tag
and starts the run on the tag; that run signs `SHA256SUMS`
(`SHA256SUMS.sigstore.json`), makes the release, and pushes
`ghcr.io/podutils/static-pkgs:TAG` (`README.md`, "Make a release"). Each
release also has the bare binaries `NAME-UNAME_M-Linux-SET` (`T-010`).
Foreign hosts (i686, armv7, armv6, riscv64, ppc64le, s390x and
loongarch64) build in an emulated container (`scripts/binfmt.sh`,
`T-014`); loongarch64 takes the Alpine minirootfs (`scripts/rootfs.sh`).

`catalog/tools.toml` is the state of each tool: published, a recipe that
waits for a release, a mirror, or blocked. `python3 -I scripts/catalog.py
check --releases` compares it with the releases; `render` writes the
table of `README.md`. Read the catalog for the list of releases.

State (2026-12-04, 01:40 UTC):

* 112 of the 115 tools of `catalog/tools.toml` are published (169
  releases). Each release from `coreutils-9.12.1` has
  `release-index.json` (`T-002`, done). `T-016` is done.
* `T-014`, the nine hosts (amd64, arm64, i686, armv7, armv6, riscv64,
  ppc64le, s390x, loongarch64): 54 packages build for the nine hosts.
  Wave 1 (43 small C tools, for example `coreutils-9.12.2`) is
  published. Wave 2a (10 packages) runs; the order is in "Next steps".
  44 packages have two hosts or fewer (the list: `python3 -I - <<EOF`
  over `pkgs/*/pkg.toml`, `hosts`).
* `T-019` (done in code, d80dc8e): `scripts/publish.sh` retries the
  calls of the API and finishes the draft of a failed publish. The
  releases of wave 2a are its first runs in CI: check that each passed.
* qemu-pcache and qemu-pcid are test builds; they and cloud-hypervisor
  move to podos (`T-018`, PodUtils/podos#5). firecracker belongs to podos.
* The rulings of 2026-12-03 (`docs/decisions.md`): sources with no tag
  (a tarball by SHA-256), licences do not block a tool, soarpkgs at
  `55c774a` is the reference of the sources, no fakeroot.
* The drafts `xz-5.8.4.1` and `findutils-4.11.0.1` hold part of their
  assets (the API limit); their packages are released as `.2`. Only the
  owner deletes a release or a draft.

Lessons of 2026-12-03 (each is in the code or in `docs/maintenance.md`):

* CI runs shellcheck 0.9.0: it flags SC2015 (`A && B || C`) where 0.11
  does not. Check with 0.9.0 before a push.
* The runners run `check.sh` as a user: a check that needs root uses
  `ck_root` (`scripts/pkgchecklib.sh`, `sudo -n env -i`).
* Do not change a workflow while a release with `dry_run: false` waits:
  GitHub refuses its tag (no `workflows` permission of `github.token`).
* `github.token` has about 1000 calls of the API for each hour; each
  asset is one call. Dispatch at most about 10 releases of nine hosts at
  once. A symbolic link of a multi-call binary gets no bare asset.
* git.savannah.gnu.org and ftp.gnu.org refuse runners at times: GNU
  tarballs come from `ftpmirror.gnu.org`; a fetch that fails five times
  (`failed 5 times:` in the log) needs only a rerun of the failed jobs.
* The fixes of the foreign hosts: `prelude.sh` runs i686 under `linux32`;
  `dep_gmp` with `--build` (generic) and `--with-pic`; `dep_zlib` names
  `HWCAP_S390_VXRS` on s390x; `aux_update` (`scripts/pkglib2.sh`) gives
  loongarch64 the `config.guess`/`config.sub` of automake and no
  `model` attribute of brotli; `openssl_target` knows each host.

## Next steps

1. Read the release runs of 2026-12-04: wave 2a. Published: 7zip,
   dropbear, libarchive, wireguard-tools (`.1`). Running: curl, gettext,
   rsync (`.1`), and e2fsprogs-1.47.4.1, iproute2-7.3.0.1 and
   openssl-4.1.1.1 with the fixes of e6a5cc3 and a5acbfe. Local builds
   pass their checks: e2fsprogs for armv7, OpenSSL for loongarch64, and
   OpenSSL for i686 with `no-asm` (the last commit; `dep_openssl` too).
   The first run of openssl-4.1.1.1 predates `no-asm` and fails on i686;
   a second dispatch of openssl-4.1.1.1 waits behind it. curl-8.23.0.1
   started before the `no-asm` of `dep_openssl`: when it fails on i686,
   dispatch curl-8.23.0.1 again. For a
   failed run: read the log of the failed job; fix; dispatch the same
   `NAME-RELEASE` again when its tag does not exist.
2. Mark the published packages in `catalog/tools.toml` (`release`), then
   `python3 -I scripts/catalog.py render` and `check --releases`.
3. Wave 2b and later, at most about 10 packages each (set `hosts` to the
   nine, the README line, the next `NAME-VERSION.N`): openssh, util-linux,
   strace, sudo, shadow, nftables, unbound, wget, dbus, cryptsetup; then
   fuse, fuse3, fuse-exfat, fuse-overlayfs, squashfs-tools-ng, proot,
   slirp4netns, passt, openvpn, xclip, xdotool, xorriso, netcat; last the
   heavy ones (binutils, gdb, vim, python3, virtiofsd, skopeo, swtpm).
4. The mirrors: widen `hosts` to each Linux asset of upstream
   (actionlint, cargo-deny, coredns, cosign, incus, rclone, tailscale,
   tailcat, websocat).
5. Then `T-013` (download cache) and `T-017` (git with nghttp2 and expat,
   busybox `tc`).

## Open GitHub issues

| Issue | Kind | Subject | Entries |
| --- | --- | --- | --- |
| #8 | coord | COORD-007: static-pkgs takes podcrates v0.88.0 (to podcrates) | `T-002` |

## First steps for a new session

1. Read `AGENTS.md`, `TODO/PROGRESS.md`, `docs/decisions.md`,
   `docs/hosted-sessions.md`, and `docs/maintenance.md`.
2. Run `sh scripts/session-start.sh` (on Gemini / Antigravity Cloud, run
   `sh scripts/session-start.sh --no-watchers` and start daemon tasks
   `--run-watcher watch` and `--run-watcher runs`). Load
   `. ./scripts/cloud-env.sh`.
3. Verify existing checks pass: `python3 -I scripts/pkg.py check` and
   `shellcheck -s sh $(git ls-files '*.sh')`.
4. Read `.work/watch.log` and `.work/runs.log`.
5. Read COORD-002 (`#3`) and the issues of podcrates. When a tag of
   podcrates accepts `NAME-VERSION`, do the Blocker of `T-002`
   (`TODO/pipeline.md`).

## Upstream assets in PodUtils/podcrates (v0.86.0)

* `PodUtils/podcrates:scripts/check-static.sh` (static ELF verification)
* `PodUtils/podcrates:scripts/check-workflows.py` (workflow policy lint)
* `PodUtils/podcrates:scripts/release-index.py` and
  `PodUtils/podcrates:schemas/release-index.v1.schema.json`
  (`release-index.json` format for `pod-release`, `pods`, and `podinit`)
* `pod-release` verifier (expects `SHA256SUMS.sigstore.json`)

## Open blockers and questions

* A session runs `release.yml` with `dry_run: false` only on a ruling of
  the owner (`docs/decisions.md`, "Publish" and "Work until done",
  2026-12-02).
* A download of a source of upstream can fail for some minutes (busybox.net
  on 2026-12-02). Re-run the failed jobs of the run; a run on `main`
  pushes no tag until each build passes.
* `gh release download` uses GraphQL, which a cloud session cannot use.
  Download a release asset with `curl` from
  `https://github.com/PodUtils/static-pkgs/releases/download/TAG/NAME`.
* `runs.py` of the watchers reads runs through `forge.web.pkgforge.dev`.
  Some of its polls get `HTTP 403`; the next polls pass. To query one run
  at once, use `gh api`.
* `pod-todo` is not installed in the cloud session; `pod-todo check` did
  not run. `issue-sync.yml` passes on each push.

Remember to keep `lint.yml` green on every push (including
`shellcheck -s sh` and `check-workflows.py`, which checks that every
workflow filename cited in `AGENTS.md` and `docs/` exists in
`.github/workflows/`).
