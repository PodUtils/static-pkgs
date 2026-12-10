Pipeline generalization, Sigstore attestation, OCI publication, and
static musl package recipe entries for `static-pkgs` (`GitHub #1`).

# T-001: Remove qemu hardcodes from pkg.py and release.yml and share ld -Map linked.txt helper (GitHub #1)

**Source:** GitHub #1
**Category:** feature
**Milestone:** M0
**Priority:** P1
**Effort:** M
**Status:** done

## Problem

Three parts of the build and release pipeline hardcode `qemu`, preventing
any second package recipe from building:

* `.github/workflows/release.yml:27` limits `inputs.package` to
  `options: [qemu]`.
* `scripts/pkg.py:32`, `scripts/pkg.py:163`, and `scripts/pkg.py:252`
  hardcode owner `qemu` instead of using the package's own `p["name"]`.
* `pkgs/qemu/build.sh` embeds the GNU `ld -Map` to `linked.txt` generator
  locally instead of calling a shared script under `scripts/`.

## Premise

* Read: `GitHub #1`, `scripts/pkg.py:32`, `scripts/pkg.py:163`,
  `scripts/pkg.py:252`, `.github/workflows/release.yml`, and
  `pkgs/qemu/build.sh`.
* `scripts/build.sh` and `scripts/assemble.sh` already accept arbitrary
  package names.

## Approach

1. Update `scripts/pkg.py` so `[[exception]]` owner validation and
   `linked()` accept `p["name"]` (matching `^[a-z0-9-]+$`) rather than
   literal `qemu`. Add a unit self-test verifying a non-`qemu` package
   name.
2. Update `.github/workflows/release.yml` so `inputs.package` accepts any
   validated recipe directory under `pkgs/` (or `all`) dynamically while
   keeping `check-static.sh`, `SHA256SUMS`, and input sanitization.
3. Extract the `ld -Map` to `linked.txt` writer from `pkgs/qemu/build.sh`
   into a shared POSIX helper script under `scripts/` and call it from
   `pkgs/qemu/build.sh`.
4. Update `PODCRATES_TAG` in `.github/workflows/lint.yml` and
   `.github/workflows/release.yml` to `v0.86.0` with refreshed SHA-256
   pins if needed.

## Decision

* 2026-12-02: `scripts/pkg.py` takes the name of the package as the owner
  of its own files. `scripts/pkg_test.py` tests it, and `lint.yml` runs
  it. `release.yml` takes the package as a string, and its job plan
  checks that the `pkg.toml` of the package exists. `scripts/link-inputs.py` reads
  the map of GNU ld; `scripts/build.sh` mounts `scripts/` read-only at
  `/scripts` in the container. Both workflows pin `PodUtils/podcrates`
  `v0.86.0`; `check-static.sh` has the same SHA-256 as at `v0.79.0`.

## Prove

```sh
python3 -I scripts/pkg.py check
for f in $(git ls-files '*.sh'); do sh -n "$f"; done
shellcheck -s sh $(git ls-files '*.sh')
```

* 2026-12-03: `release.yml` takes the package `all` (issue #1, item 1):
  a dry run only; the job `all` starts one dry run of `release.yml` for
  each package of `pkgs/`. A release stays one package: `all` with
  `dry_run: false` fails in plan.

## Done

2026-12-02, commit `8a02425`. The commands of Prove pass, with
`python3 -I scripts/pkg_test.py` (7 cases, 0 faults; 5 faults on the
`scripts/pkg.py` of the commit before). The dry run 46835667231 of
`release.yml` (`qemu` `11.1.3.1`) ran `scripts/link-inputs.py` in the
container on both hosts, and `scripts/pkg.py linked` gave 0 faults on
each `linked.txt`.

# T-002: Switch release attestation to SHA256SUMS.sigstore.json and emit release-index.json (GitHub #1)

**Source:** GitHub #1
**Category:** feature
**Milestone:** M1
**Priority:** P1
**Effort:** M
**Status:** done

## Problem

Under the owner's ruling of 2026-12-01 (`docs/decisions.md`), releases
must replace `NAME-RELEASE.attestation.jsonl` with
`SHA256SUMS.sigstore.json` (a Sigstore bundle of `SHA256SUMS` verifiable
by `pod-release` of `PodUtils/podcrates`) and emit `release-index.json`
(`release-index.v1`, matching
`PodUtils/podcrates:scripts/release-index.py` and
`PodUtils/podcrates:schemas/release-index.v1.schema.json`) so
`pod-release`, `pods`, and `podinit` can verify and consume assets
uniformly.

## Premise

* Read: `GitHub #1`, `AGENTS.md`, `README.md`, `scripts/assemble.sh`,
  and `.github/workflows/release.yml`.
* Existing release `qemu-11.1.3` stays immutable and keeps its original
  `.attestation.jsonl`.

## Approach

1. Update `.github/workflows/release.yml` publish job to sign
   `SHA256SUMS` with `cosign sign-blob --bundle SHA256SUMS.sigstore.json`
   using OIDC (`id-token: write`) and attach `SHA256SUMS.sigstore.json`
   instead of `$TAG.attestation.jsonl`.
2. Generate `release-index.json` (`release-index.v1`) during assembly
   using `PodUtils/podcrates:scripts/release-index.py` (pinned by SHA-256)
   and include it in `SHA256SUMS` and the release assets.
3. Update `scripts/assemble.sh`, `README.md`, and `AGENTS.md` to reflect
   the new release asset set and `pod-release` verification command.
4. Verify with a dry run of `.github/workflows/release.yml` and
   `pod-release` schema validation.

## Decision

* 2026-12-02: `pod-release` checks the signer
  `.../release.yml@refs/tags/TAG` (`Index::signed_as`, `Identity`). A run
  of `workflow_dispatch` on `main` has the identity of `refs/heads/main`.
  The run on `main` with `dry_run: false` therefore pushes the tag and
  starts `release.yml` on the tag (`assets_run`: its own run id), as the
  release workflow of podcrates does. The run on the tag downloads the
  assets of that run, checks them against `SHA256SUMS`, signs
  `SHA256SUMS` with cosign, and makes the release. The run on the tag
  builds nothing again.
* 2026-12-02: `release-index.py`, the schema `release-index.v1` and
  `valid_tag` of `pod-release` (podcrates v0.87.0) accept only a tag that
  starts with `v` or a digit. The tags of static-pkgs are `NAME-VERSION`.
  COORD-002 (`#3`) asks podcrates to accept them. Until then a release
  has `SHA256SUMS.sigstore.json` and no `release-index.json`.

* 2026-12-02: the first signed release is `jq-1.8.2`. The run 46903621829
  on `main` built, assembled, checked the image and pushed the tag. The
  run 46903932110 on the tag checked the run of the assets, signed
  `SHA256SUMS`, and published `SHA256SUMS.sigstore.json` with the release.
  The check of the bundle passes with the identity
  `release.yml@refs/tags/jq-1.8.2`, and fails on a changed copy and on the
  identity of `main`. sigstore-python (`sigstore verify identity`) on a
  download gives `OK: SHA256SUMS`.

## Prove

```sh
python3 -I scripts/pkg.py check
for f in $(git ls-files '*.sh'); do sh -n "$f"; done
shellcheck -s sh $(git ls-files '*.sh')
```

* 2026-12-03: podcrates v0.88.0 (commit `ccfca29`) accepts the tags
  `NAME-VERSION` (COORD-002). `scripts/podcrates.sh` fetches
  `release-index.py` and the static `pod-release` of the release v0.88.0,
  each by SHA-256 (COORD-164, PodUtils/podcrates#295). `scripts/assemble.sh` writes `release-index.json` before
  `SHA256SUMS`; the run on `main` checks it with `pod-release sums --all`,
  and the run on the tag with `pod-release verify --all` after the
  signature. A local test: the index of the files of `jq-1.8.2.1` passes
  `pod-release sums --all` (35 files); `pod-release verify` of
  `jq-1.8.2.1` passes, and fails with the tag `jq-1.8.2` (exit 77).
  Done when the first release with the index passes the run on the tag.

## Start condition

`T-001` is done.

## Done

2026-12-03. The release `coreutils-9.12.1` has `release-index.json`
(224 files). `pod-release verify --repo PodUtils/static-pkgs --tag
coreutils-9.12.1` passes on a download. COORD-002 (`#3`) is closed;
COORD-007 (`#8`) gives the take of v0.88.0 to podcrates.

# T-003: Publish static package archives and digests to ghcr.io/podutils/static-pkgs (GitHub #1)

**Source:** GitHub #1
**Category:** feature
**Milestone:** M1
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

Under the owner's ruling of 2026-11-19 (`PodUtils/podcrates#236`,
`docs/decisions.md`), every `PodUtils` release workflow must also publish
release binaries and assets to `ghcr.io/podutils/<REPO>`. Currently
`.github/workflows/release.yml` publishes only to GitHub Releases.

## Premise

* Read: `GitHub #1`, `.github/workflows/release.yml`, and
  `docs/decisions.md` ("ghcr.io").
* `PodUtils/podcrates` documents the OCI push and digest-summary pattern
  used across `PodUtils` releases.

## Approach

1. Add an OCI publication step/job to `.github/workflows/release.yml`
   (with scoped `packages: write` permission only on the publish job)
   pushing each package's release archives and checksums to
   `ghcr.io/podutils/static-pkgs` tagged by `NAME-RELEASE`.
2. Record each published OCI digest beside the asset SHA-256 in the
   release notes and `release-index.json`.
3. Verify the dry-run build path produces OCI payloads without pushing
   and passes `check-workflows.py`.

## Decision

* 2026-12-02: one image index for each release,
  `ghcr.io/podutils/static-pkgs:NAME-RELEASE`, with one `FROM scratch`
  image for each host. The root of each image holds the files of the
  archives of its host (`scripts/image.sh`). The job `image` of each run on
  `main` builds the images to files and compares them with the archives.
  The job `push` of the run on the tag pushes the index, compares each
  platform pulled by digest, attests its provenance in the registry, and
  writes the digests into the body of the release. `release-index.json`
  has no field for a digest: the body of the release holds them.

## Prove

```sh
python3 -I scripts/pkg.py check
for f in $(git ls-files '*.sh'); do sh -n "$f"; done
shellcheck -s sh $(git ls-files '*.sh')
```

## Start condition

`T-002` is done.

## Done

2026-12-02, commit `ec1e520`. The dry run 46898886960 of `qemu` built the
images of both hosts to files: each holds the 132 files of its archives,
byte for byte. The run 46903932110 on the tag `jq-1.8.2` pushed
`ghcr.io/podutils/static-pkgs:jq-1.8.2` (index
`sha256:d3bbc4afa16cd06c9dcfe9847d6319a338266cf1c1769799fce0f550f2152b37`),
compared each platform pulled by digest with its archives, attested the
provenance in the registry (`gh attestation verify` passes), and wrote the
digests into the body of the release. The image pulls with no login, and
`docker run --network none IMAGE@DIGEST jq --version` gives `jq-1.8.2`.

# T-004: Add digest-pinned static musl devbox tool recipes for x86_64 and aarch64 (GitHub #1)

**Source:** GitHub #1
**Category:** feature
**Milestone:** M2
**Priority:** P2
**Effort:** L
**Status:** done

## Problem

Distroless, immutable, and rootless `T4`/`T6` hosts provisioned by
`podinit` and `pods` require zero-distro-dependency static musl devbox
binaries pinned by SHA-256 (`GitHub #1`): `tmux`, `ripgrep` (`rg`),
`fd`, `jq`, `git` (with `git-remote-https` static TLS), `age` (`age` +
`age-keygen`), `busybox`, `socat`, and `bubblewrap` (`bwrap`), built for
both `linux-amd64` and `linux-arm64`.

## Premise

* Read: `GitHub #1`, `pkgs/qemu/pkg.toml`, `pkgs/qemu/build.sh`,
  `pkgs/qemu/check.sh`, and `AGENTS.md`, section 3.
* Every recipe must pin its build container by digest, upstream source by
  commit or tarball SHA-256 (plus upstream GPG/minisign key when signed),
  pass `check-static.sh` (no `PT_INTERP`, no `DT_NEEDED`), pass
  `scripts/pkg.py linked` copyleft source audits, and execute `--version`
  inside a `scratch` container.

## Approach

1. Add recipes under `pkgs/` starting with simple tools (`jq`, `age`,
   `busybox`, `socat`, `bubblewrap`), then Rust tools (`ripgrep`, `fd`),
   then C tools with dependencies (`tmux`, `git` with static TLS).
2. Each recipe ships `pkg.toml`, `build.sh` (calling the shared `ld -Map`
   helper from `T-001`), `check.sh` (including `--version` in a `scratch`
   container and `check-static.sh`), `README.md`, and `keys/` when
   upstream signs releases.
3. Prove each recipe with `scripts/pkg.py check`, `shellcheck -s sh`, and
   `release.yml` (`dry_run: true`) on both `amd64` and `arm64`, then
   publish and update `README.md` package table.

## Decision

* 2026-12-02: two workers write the recipes in parallel, each in a local
  worktree (`docs/hosted-sessions.md`): one does `jq`, `busybox`,
  `socat`, `bubblewrap` and `tmux`; one does `age`, `ripgrep`, `fd` and
  `git`. The lead merges each recipe after its local build and check,
  runs the dry run of `release.yml` on both hosts, and publishes it.

## Prove

```sh
python3 -I scripts/pkg.py check
for f in $(git ls-files '*.sh'); do sh -n "$f"; done
shellcheck -s sh $(git ls-files '*.sh')
```

## Start condition

`T-001` is done.

## Done

2026-12-02, commit `55dbf17`. Each recipe passed its local build and check
on linux-amd64, then the dry run of `release.yml` on both hosts: each
binary passes `check-static.sh`, reports its version, passes a functional
test and runs in a `scratch` container; each `linked.txt` has 0 faults;
the image of each host holds the files of its archives. The releases
`jq-1.8.2`, `busybox-1.38.0`, `socat-1.8.1.3`, `bubblewrap-0.13.1`,
`tmux-3.8`, `age-1.4.0`, `ripgrep-16.0.0`, `fd-10.5.2` and `git-2.56.1`
are published with `SHA256SUMS.sigstore.json` and the image
`ghcr.io/podutils/static-pkgs:TAG`. For each release, sigstore-python
(`sigstore verify identity`, identity `release.yml@refs/tags/TAG`) gives
`OK: SHA256SUMS` on a download, and the image pulled by digest runs the
tool with `--network none`. The run of `busybox-1.38.0` on `main` failed
once (busybox.net did not answer for 11 minutes); a re-run of the failed
jobs passed.

* git links Mbed TLS 3.6.8 (Apache-2.0 OR GPL-2.0-or-later), not
  OpenSSL 3 (Apache-2.0 only), so that the static git (GPL-2.0-only)
  holds no part with a licence that is not compatible with GPL-2.0.
* ripgrep and fd build from the crate of crates.io (SHA-256), with the
  commit of `.cargo_vcs_info.json` checked against the tag.

# T-018: Stop the releases of qemu and cloud-hypervisor when podos holds them (PodUtils/podos#5)

**Source:** COORD-004 of podos (PodUtils/podos#5), the owner, 2026-12-03 (`docs/decisions.md`)
**Category:** chore
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** done

## Problem

The owner (2026-12-03, "Distribution to podos") gives each kernel, image and hypervisor to podos. podos builds QEMU (with the variants `qemu-pcache` and `qemu-pcid`) and Cloud Hypervisor from source. static-pkgs must make no new release of them once a podos release holds them.

## Premise

* Read: PodUtils/podos#5, `catalog/tools.toml`, `pkgs/qemu*`, `pkgs/cloud-hypervisor`.
* The existing releases stay: pins of `pod-services` point to them.

## Approach

1. When podos amends #5 with its tag: set the four tools of `catalog/tools.toml` to `blocked` (notes: the podos release), or remove their packages from `pkgs/`.
2. Keep `scripts/binfmt.sh` on the qemu-user of `qemu-11.1.3.1` until a podos release has a static qemu-user; then pin it.
3. Answer #5 by a COORD issue `(to podos)` with the commit.

## Decision

* 2026-12-08: podos amended PodUtils/podos#5: `podos-20261204-36fdae2`
  holds `qemu`, `qemu-pcache`, `qemu-pcid`, `cloud-hypervisor` and
  `firecracker`, static-pie, for amd64 and arm64 hosts, each in its
  signed `SHA256SUMS`. The entry can start.
* 2026-12-08: `catalog.py check` refuses `blocked` for a tool with a
  directory in `pkgs/`. The four tools keep their state (`published`,
  `test-build`) and their packages. Their notes name
  `podos-20261204-36fdae2`.
* 2026-12-08: the guard: `pkg.toml` of `qemu`, `qemu-pcache`,
  `qemu-pcid` and `cloud-hypervisor` has `moved-to = "PodUtils/podos"`.
  `scripts/pkg.py publishable` exits 1 for it, and the plan of
  `release.yml` runs it when `dry_run` is false. A dry run still builds.
  `scripts/pkg_test.py` tests it.
* 2026-12-08: `podos-20261204-36fdae2` has the qemu-user of an amd64
  host for `aarch64`, `arm`, `i386`, `loongarch64`, `ppc64`, `ppc64le`,
  `riscv64`, `s390x` and `x86_64`
  (`qemu-TARGET-11.1.3-linux-amd64.tar.gz`). The five tarballs of
  `scripts/binfmt.sh` have the same SHA-256 as the assets of
  `qemu-11.1.3.1`. The bundle `SHA256SUMS.sigstore.json` (Sigstore
  bundle v0.3, `hashedrekord`) signs `SHA256SUMS` with the identity
  `https://github.com/PodUtils/podos/.github/workflows/release.yml@refs/heads/main`
  (commit `36fdae236a00e44bc6f8df82c9477bc52f8f23d8`). `binfmt.sh` stays
  on `qemu-11.1.3.1`: the bytes are the same, and its releases do not
  change.

## Prove

```sh
python3 -I scripts/pkg.py check
python3 -I scripts/catalog.py check
```

## Done

2026-12-08. Commit `d38510b`: `moved-to` stops a new release of the four
packages. COORD-010 (GitHub #31) answers PodUtils/podos#5.

# T-019: A release survives the API limit of github.token

**Source:** the runs of 2026-12-03 (`docs/maintenance.md`, "A release")
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

## Problem

With about 40 releases at once, `github.token` reached its limit of the API of GitHub. The job `tag` pushed the tag, and then `gh workflow run` of the run on the tag failed. The job `publish` failed after `gh release create` made the draft, and a rerun fails on the draft.

## Premise

* Read: the logs of the failed runs of 2026-12-03, `release.yml`.
* Measured: about 40 releases of nine hosts at once reach the limit.

## Approach

1. The job `tag`: try `gh workflow run` again on HTTP 403 (rate limit), with a wait, for up to one hour.
2. The job `publish`: when the draft of the tag exists, upload the missing files (`gh release upload --clobber`), then publish the draft; never a second release.
3. Change `release.yml` only when no run with `dry_run: false` waits (`docs/maintenance.md`).

## Decision

* 2026-12-04: `scripts/publish.sh`: `retry` (2, 4, 8, ... minutes, at
  most 70 in all) for `gh workflow run` of the job `tag`; `release`
  makes the draft, uploads each file (`--clobber`), then publishes; a
  draft of a failed run takes the files again; a published release does
  not change (exit 1). A test with a stub `gh` passes the three cases.

* 2026-12-04: the first runs in CI pass. The seven releases of wave 2a
  (7zip, dropbear, libarchive, wireguard-tools, e2fsprogs, iproute2 and
  rsync, each `.1`) publish through `scripts/publish.sh`.

* 2026-12-04: the publish of util-linux-2.42.4.1 (about 1100 assets,
  nine hosts) reached the API limit; the job stopped at its limit of 30
  minutes while `retry` waited. The job `publish` has 360 minutes, the
  job `tag` 80 (the 70 minutes of `retry`). A rerun of the failed jobs
  uses the scripts of the tag, which upload each file again: util-linux
  needs a new release `2.42.4.2`.

* 2026-12-04: `scripts/publish.sh release` reads each page of the list
  of releases (more than 100), keeps each asset of a draft with the
  SHA-256 of its file, sends each other file with one POST to
  uploads.github.com (`gh release upload --clobber` after a failed
  POST), and checks that the assets are the files with their SHA-256
  before it publishes. A test with a stub `gh` passes four cases (a new
  release with two failed POSTs, a published release, a draft with half
  the assets and one stale asset, a draft with an extra asset).

## Prove

```sh
actionlint .github/workflows/*.yml
```

## Done

2026-12-04. The first releases of wave 2a with `scripts/publish.sh` (7zip-26.06.1,
dropbear-2026.94.1, libarchive-3.8.11.1, wireguard-tools-1.0.20260223.1)
passed, and util-linux-2.42.4.3 (about 1100 assets) passed through the API limit.


# T-020: Re-release node, cargo-deny and incus with release-index.json, bare assets and the Sigstore bundle (GitHub #22, #24)

**Source:** GitHub #22, GitHub #24
**Category:** release
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

## Problem

Five current releases of the catalog have no `release-index.json`:
`cargo-deny-0.22.2`, `cloud-hypervisor-55.0`, `incus-7.7.0`,
`node-26.14.0` and `qemu-11.1.3.1`. `node-26.14.0` and `qemu-11.1.3.1`
also have no `SHA256SUMS.sigstore.json` (only `*.attestation.jsonl`), and
no bare assets: `qemu-11.1.3.1` lacks 32 (16 programs on amd64 and
arm64), `node-26.14.0` lacks `node-x86_64-Linux-full` and
`node-aarch64-Linux-full`. A consumer of `pod-release verify` and
`release-index.v1` cannot take them in the same way as the other
releases.

## Premise

* Read: the issues, the asset lists of the five releases (the meta issue
  GitHub #28 verified each claim on 2026-12-08), `catalog/tools.toml`.
* qemu, qemu-pcache, qemu-pcid and cloud-hypervisor move to podos
  (`T-018`): `podos-20261204-36fdae2` holds them. static-pkgs makes no
  new release of them; their releases stay for their pins.
* Not measured: why the mirrors cargo-deny and incus have no index.

## Approach

1. node: `node-26.14.0.1` with the hosts of `T-014`.
2. cargo-deny and incus: find why the index is absent, fix the cause,
   and release `cargo-deny-0.22.2.1` and `incus-7.7.0.1`.
3. qemu and cloud-hypervisor: no new release (`T-018`); record it in
   the catalog notes.

## Decision

* 2026-12-08: the cause for cargo-deny and incus: the release came
  before `release-index.json` existed. Both tags point to `abb0387`.
  The commit `55adfae` (`release-index.json` in `release.yml` and
  `scripts/assemble.sh`) came to `main` at 2026-12-03 16:46:18 UTC.
  `cargo-deny-0.22.2` (16:36:15) and `incus-7.7.0` (16:38:38) are older.
  Each release after 16:46 has the index, the mirrors included
  (`actionlint-1.7.12.1`, `coredns-1.15.0.1`). The mirror path has no
  defect. Both releases have the bare assets and
  `SHA256SUMS.sigstore.json`.
* 2026-12-08: the fix is a rebuild with no change of a file:
  `release.yml` with `cargo-deny` `0.22.2.1` and `incus` `7.7.0.1`
  (a dry run first). Then the catalog names the new releases.
* 2026-12-08: of the current releases of the catalog, only these have
  no `release-index.json`: `cargo-deny-0.22.2`, `cloud-hypervisor-55.0`,
  `incus-7.7.0`, `node-26.14.0` and `qemu-11.1.3.1`. Only `node-26.14.0`
  and `qemu-11.1.3.1` have no `SHA256SUMS.sigstore.json`.

* 2026-12-08: `cargo-deny-0.22.2.1` and `incus-7.7.0.1` are published
  (dry runs 47974116369 and 47974120112), each with `release-index.json`
  and `SHA256SUMS.sigstore.json`. Open: `node-26.14.0.1` (`T-014`).

## Prove

```sh
python3 -I scripts/pkg.py check
python3 -I scripts/catalog.py check
```

## Done

2026-12-10. `node-26.14.0.1` (the publish run 48272430250, the run on
the tag 48331824532) is published with `release-index.json`,
`SHA256SUMS.sigstore.json` and the bare assets. `sh
scripts/verify-release.sh node-26.14.0.1` gives 0 faults (sums, digest,
bundle, index, static and bare on nine hosts). `cargo-deny-0.22.2.1` and
`incus-7.7.0.1` are published. The catalog names the three new releases.
`python3 -I scripts/catalog.py check --releases` passes. qemu and
cloud-hypervisor have no new release (`T-018`). GitHub #22 and #24 are
answered and closed in `TODO/github.txt` and `TODO/issues.md`.

# T-021: Verify each published release after the publish (GitHub #25)

**Source:** GitHub #25
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

`release.yml` checks a package before the publish, but no repeatable
audit downloads each published release and verifies its assets. An
outside audit found defects that the checks of the build do not catch:
missing bare assets (GitHub #22), missing index metadata (GitHub #24),
and a race in `parallel` of moreutils (GitHub #23).

## Premise

* Read: the issue, `scripts/catalog.py check --releases` (it compares
  the catalog with the release names only), `scripts/publish.sh`.
* The run on the tag already runs `pod-release verify --all`.

## Approach

1. A command (`scripts/verify-release.sh TAG DIR` or a part of
   `scripts/pkg.py`) downloads a release into a new directory, checks
   `SHA256SUMS`, the Sigstore bundle and `release-index.json`
   (`pod-release verify --all`), checks each ELF member and bare asset
   with `check-static.sh`, compares each bare asset with its member of
   the archive, and runs the `check.sh` of the tag for each host.
2. The output gives one state for each check and host: pass, fail,
   skip of the environment, or not tested (`T-027`).
3. A workflow `verify.yml` runs it for each current release of the
   catalog by `workflow_dispatch` and on a schedule.

## Decision

* 2026-12-08: `scripts/verify-release.sh TAG [DIR]` verifies one release
  and `scripts/verify-catalog.sh [DIR]` verifies the release of each
  published tool (`docs/maintenance.md`, "Verify a published release").
  `scripts/verify_release.py` holds the parts with no network, and
  `scripts/verify_release_test.py` tests them with fixtures.
* The list of the assets comes from `gh api` with `GH_TOKEN`, else from
  forge.web.pkgforge.dev, else from api.github.com. Each download and
  each read of the API has 5 tries; then the exit is 69.
* The command reuses the tools of `release.yml`: `scripts/podcrates.sh`
  gets `check-static.sh` and `pod-release` at the pins that it reads from
  `release.yml`. `pod-release verify --all` checks the bundle, and
  `pod-release sums --all` checks the index. No other code checks the
  signature.
* The rule of the bare assets is the rule of `scripts/assemble.sh` with
  `pkg.toml` at the tag. A release with no bare assets (before
  2026-12-03) has a fault for each program. A bare asset of a symbolic
  link or of a name with `+` (the rule of `assemble.sh` before
  2026-12-04) passes when it has the bytes of its member.
* `check-static.sh` checks each ELF member with the class and the machine
  of its host, and each bare asset. An ELF file of another machine (the
  firmware `hppa-firmware64.img` of the data archive of qemu) is counted,
  not checked: it is not a program of the host.
* A release with only `TAG.attestation.jsonl` has the faults `bundle:
  absent` and `index: absent`. The file is not a fault of `SHA256SUMS`.
* 2026-12-08: a package with `moved-to` in `pkg.toml` at the tag, or on
  the checkout (`T-018`), gets the state `frozen` for a fault of bundle,
  index and bare: podos makes its new releases, and its old releases stay
  for their pins. `frozen` is not a fault. Sums, digest, static and check
  stay faults.
* `.github/workflows/verify.yml` runs `verify-catalog.sh` each week and
  by `workflow_dispatch` (input `tag`: one tag or `all`; `run_checks`).
  `lint.yml` runs `scripts/verify_release_test.py`.

## Prove

```sh
python3 -I scripts/pkg.py check
```

## Done

2026-12-08. `verify.yml` (the run 48015353665) verified the 111 published
releases of the catalog on GitHub: one fault, `node-26.14.0` (no bundle,
no index, no bare assets; `T-014`, `T-020`). qemu-11.1.3.1 and
cloud-hypervisor-55.0 have the state `frozen` (`T-018`).


# T-035: Check the SSH signature of a signed git tag

**Source:** T-032 (the tag v0.37.10002026120700 of gvx has an SSH signature)
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** done

## Problem

`tag_check` of `scripts/pkglib.sh` checks an OpenPGP signature of a tag
only. The tags of gvx have an SSH signature, so the build of gvx checks
the commit of the tag but not its signature.

## Premise

* Read: the tag object `c227af77a9e6f1e52662e1532f77193a1c1b7a5b` of
  gfire-sigs/gvx has an SSH signature (T-032).
* Measured 2026-12-10: 8 pinned tags of `[source]` have an SSH
  signature: cloud-hypervisor `v55.0`, cosign `v3.1.6`, gvx, openssh
  `V_10_6_P2` (the build checks the OpenPGP signature of the tarball),
  pkgconf `pkgconf-3.0.11`, tailcat `v0.8.0`, tailscale-ws `v1.106.4`,
  zig `0.17.1`. 56 have an OpenPGP signature, 17 are unsigned tag
  objects, 40 are lightweight tags. The fetch of `libaio-0.3.113`
  (pagure.io, a dep of qemu) failed through the proxy.

## Approach

1. Give `tag_check` an allowed-signers file allowed_signers in the directory keys of the package
   and verify with `git -c gpg.format=ssh -c
   gpg.ssh.allowedSignersFile=FILE verify-tag`.
2. Add the key of upstream for gvx.

## Prove

```sh
sh scripts/build.sh gvx 0.37.10002026120700 amd64 OUT/gvx
```

## Done

2026-12-10, commit `420025d`. `tag_check` of `scripts/pkglib.sh`: with
no OpenPGP signer and with `keys/allowed_signers`, it checks that the
tag object names the commit and runs `git verify-tag` with
`gpg.format=ssh`, `gpg.ssh.program=ssh-keygen` and that file. A package
with no such file has the behaviour of before. `pkgs/gvx/keys/allowed_signers`
holds the key of lemon-mint (`https://github.com/lemon-mint.keys` and
the SSH signing keys of GitHub, fingerprint
`SHA256:ve/NDFd6D745dY0dDdW40vg16Yc8XL+RUO2f7QfUTnE`). The build of gvx
installs `openssh-keygen`.

* `sh scripts/build.sh gvx 0.37.10002026120700 amd64 OUT` passes: two
  times `Good "git" signature for ice.lemons.mint@gmail.com`.
* `tag_check` in the pinned Alpine container: another key fails (`No
  principal matched`), a changed tag object fails (`incorrect
  signature`), no `ssh-keygen` fails, no `allowed_signers` passes as
  before.
* The dep cache key has the SHA-256 of `scripts/pkglib.sh`: this change
  gives a new key to each dep of each package (one rebuild of each dep).

# T-036: Run the Windows programs of tailscale-ws in the check

**Source:** T-033 (the review of the Windows step, 2026-12-10)
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

## Problem

AGENTS.md section 2 asks each binary to report its version, and its
check to test it. `pkgs/tailscale-ws/check-windows.sh` finds the long
version as a string in `tailscale.exe` and `tailscaled.exe`, but it does
not run them: the build image has no wine.

## Premise

* Measured (2026-12-10): the Windows programs build and pass
  `scripts/check-pe.py`; no `--version` ran.
* Alpine 3.24 has `wine` (about 418 MiB). The runner of the check is
  ubuntu-24.04.
* Read: `release.yml` runs `check.sh` on the runner (ubuntu-24.04) as
  the user of the runner, with docker. `ck_scratch` of
  `scripts/pkgchecklib.sh` already uses docker there.
* Measured 2026-12-10: `apk add wine` in a container of `build.image`
  gives wine-11.0 (about 17 s). Under it, with `--network none`,
  `tailscale.exe --version` and `tailscaled.exe --version` of the
  windows-amd64 build give `1.106.4`, the commit
  `495fc46e0376ace00c2c941cafd9d43a7be01e73` and the long version
  `1.106.4-t495fc46e0-g8c22e2f8a` (exit 0). The check of windows-amd64
  takes 50 s. With a `wine` on PATH that gives `1.106.3`, the check
  stops ("gives '1.106.3', not '1.106.4'"); with a `wine` that fails,
  the check stops ("wine tailscale.exe --version fails").

## Approach

1. Run `tailscale.exe --version` and `tailscaled.exe --version` under
   wine in the check of the host windows-amd64 (wine of the runner or of
   the image), and compare with the version of pkg.toml.
2. Keep the exact skip only when wine cannot start.

## Decision

* 2026-12-10: `check-windows.sh` runs both programs under the `wine` of
  the host, else under wine of Alpine in a container of `build.image`
  (`apk add wine`, `docker commit`, then `docker run --network none`).
  It compares the first line with `version`, the line `tailscale
  commit` with `source.commit`, and the long version with
  `VERSION-tCOMMIT9-gQUEUE9` and the line `other commit`. A failure of
  `apk add` or of wine stops the check. It skips the step only with no
  `wine` command and no `docker` command. `release.yml` does not change.

## Prove

```sh
sh pkgs/tailscale-ws/check.sh OUT/dist 1.106.4 windows-amd64
```

## Done

2026-12-10. The command of Prove passes on the local build of
windows-amd64 (wine-11.0 of Alpine in a container of `build.image`):
both programs give `1.106.4` and the long version
`1.106.4-t495fc46e0-g8c22e2f8a`. Not measured: the check on a runner of
GitHub.

# T-037: The notes of a release name no signer for a tarball with no signature

**Source:** T-033 (the review of the Windows step, 2026-12-10)
**Category:** defect
**Milestone:** M3
**Priority:** P3
**Effort:** S
**Status:** done

## Problem

For a tarball with no `source.signer`, `scripts/assemble.sh` writes
"signed by \`\`" in the notes of the release and prints `pkg: no key
source.signer`. 38 packages have this text.

## Premise

* Read: the review of 2026-12-10 ran assemble.sh on jq-1.8.2.2 and
  tailscale-ws.

## Approach

1. Write "pinned by its SHA-256" when `source.signer` is absent. Keep
   the text for a package with a signer.
2. Write no `Upstream:` line for a tarball with no git source (17
   packages, as bash): the line had empty values and `pkg: no key`
   messages.

## Prove

```sh
sh scripts/assemble.sh   # on a scratch copy of the dist of a package with no signer
```

## Done

2026-12-10. `scripts/assemble.sh` tests each key with `pkg get ... > /dev/null
2>&1` before it uses the key. `scripts/pkg.py` is not changed.
Measured on the dist and source files of the published releases
`tree-2.2.1.1` (no signer) and `jq-1.8.2.2` (signer), 9 hosts each:

* `assemble.sh` on main and on the fix gave the same exit code 0. The
  log of tree on main has 1 line `pkg: no key source.signer`. The log
  with the fix has 0 lines.
* The notes of jq are identical. The notes of tree differ in one line:
  the text "signed by (empty)" became `pinned by its SHA-256.`
* The same lines for the other kinds, run on main and on the fix:
  tailscale and shellcheck (mirror, no signer) have the same change as
  tree. node (`source.sums`, signer) is identical. bash (tarball only,
  signer) loses the line `Upstream:` with empty values and 3 stderr
  messages.

# T-038: Check the SSH signatures of the other SSH-signed tags

**Source:** T-035 (the scan of 124 pinned git tags, 2026-12-10)
**Category:** feature
**Milestone:** M3
**Priority:** P3
**Effort:** M
**Status:** done

## Problem

The tags of cloud-hypervisor, cosign, pkgconf, tailcat, tailscale-ws and
zig have SSH signatures. Their builds check the commit of the tag only.
`tag_check` also accepts each key of `keys/allowed_signers` and does not
compare the principal with the email of the tagger.

## Premise

* Measured (T-035): the scan of the pinned tags; a file that lists the
  key of gvx under another principal passes.
* Different maintainers sign the tags of tailscale/tailscale. A key that
  is not in the file stops the scheduled publish of tailscale-ws.

## Approach

1. Compare the principal of `Good "git" signature for PRINCIPAL` with the
   email of the tagger line.
2. Add `keys/allowed_signers` (the keys of the taggers, from
   `https://github.com/USER.keys`, checked locally) and `openssh-keygen`
   to each package. cloud-hypervisor moved to podos: skip it.
3. For tailscale-ws, list each maintainer that signs a release tag, and
   let the scheduled publish open an issue on an unknown key.

## Decision

* tailscale-ws keeps the check of the commit and of the bytes of the
  tarball, with no check of the signature of the tag (the lead,
  2026-12-10). Its release tags have an SSH signature or an OpenPGP
  signature, by different maintainers, and one SSH key is not a GitHub
  signing key. A pin of these keys stops the scheduled publish on each
  new signer, and `tag_check` takes one form for each package.

## Prove

```sh
sh scripts/build.sh NAME RELEASE amd64 OUT/NAME
```

## Done

2026-12-10 (steps 1 and 2; step 3 is open).

* `tag_check` of `scripts/pkglib.sh`: after `git verify-tag` passes, it
  compares the principal of `Good "git" signature for PRINCIPAL` with
  the email of the `tagger` line of the tag object. When they differ,
  the build stops.
* `scripts/mirror.sh`: with `keys/allowed_signers`, it installs
  `openssh-keygen`, fetches the tag and runs `tag_check` in place of
  `git ls-remote`.
* `keys/allowed_signers` (the key of the tagger, the source and the date
  in the header of the file):

| Package | Tag | Tagger | Key (fingerprint) | Source |
| --- | --- | --- | --- | --- |
| cosign | `v3.1.6` | `steiza@github.com` | `SHA256:OPQVdZQIsOfhNelTY43zdd2sUODdeCq/p2wK9mqZMPw` (ECDSA P-256) | SSH signing keys of steiza (id 1059955) |
| pkgconf | `pkgconf-3.0.11` | `ariadne@ariadne.space` | `SHA256:z3PhywAR5VOxU+rl30+PGtN9Mh4xxdSSD8ymllupnwY` | kaniini.keys, SSH signing keys of kaniini (id 1046260) |
| tailcat | `v0.8.0` | `bradfitz@tailscale.com` | `SHA256:5Y4vTmdS4IIZhkCrvpM/xun6RuA8HQv+FNjymOcUZPc` | bradfitz.keys, SSH signing keys of bradfitz (id 1128009) |
| zig | `0.17.1` | `alex@alexrp.com` | `SHA256:7B/LJ7bpR1eX8aCXSr4mtd5M45VMPKcx9zY8e95b5QM` | alexrp.keys, SSH signing keys of alexrp (id 41376) |

* The build of pkgconf installs `openssh-keygen`.
* Measured: `git_fetch` and `tag_check` in the pinned Alpine container,
  for each of cosign, pkgconf, tailcat, zig and gvx: the file of the
  package passes; the key of another package under the principal of the
  tagger fails (`No principal matched`); the key of the package under
  another principal fails (`the SSH signer ... is not the tagger ...`).
* Measured: `sh scripts/build.sh tailcat 0.8.0 amd64 OUT` passes
  (`the SSH signature of bradfitz@tailscale.com passes`).
* The dep cache key has the SHA-256 of `scripts/pkglib.sh`: this change
  gives a new key to each dep of each package.
* Open (step 3): tailscale-ws. The last 7 release tags of
  tailscale/tailscale have two taggers and two forms of signature: Nick
  O'Neill (SSH, `v1.104.6` to `v1.106.1`, `v1.106.4`) and Jonathan
  Nobels (OpenPGP, `v1.106.2`, `v1.106.3`). `tag_check` accepts one form
  for each package.
