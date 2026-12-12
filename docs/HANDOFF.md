# Session handoff

## Current state

`static-pkgs` builds each package of `pkgs/` (113 packages) in a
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

State (2026-12-12):

* 124 of the 127 tools of `catalog/tools.toml` are published. Each
  current release has `release-index.json`, `SHA256SUMS.sigstore.json`
  and its bare assets. qemu, qemu-pcache, qemu-pcid and
  cloud-hypervisor have `moved-to = "PodUtils/podos"` (`T-018`):
  `release.yml` refuses a non-dry run of them, and `verify` gives their
  old releases the state `frozen`.
* `node-26.14.0.1` (the nine hosts, the Temporal API) and
  `apptainer-1.6.0.1` (links `proot-rootless` and `archivemount`) are
  published (2026-12-09). `scripts/verify-release.sh` gives 0 faults for
  each. `T-014`, `T-020`, `T-028`, `T-030` and `T-031` are done.
* `gvx-0.37.10002026120700` (rungvx with five patches, `T-032`, GitHub
  #33) and `tailscale-ws-1.106.4.1` (`T-033`, GitHub #34: nine Linux
  hosts and windows-amd64 with the NSIS installer; now
  `tailscale-ws-1.106.4.2`) are published
  (2026-12-10). `tailscale-ws-upstream.yml` (each 6 hours) publishes
  each new stable tag of upstream (`docs/maintenance.md`). Not measured:
  the installer on a real Windows host.
* GitHub #42: `uml-utilities-20070815`, `ntfs-3g-2026.11.30` and
  `libnbd-1.24.4` and `criu-4.3.1` are published (2026-12-11, `T-040`
  to `T-043`). GitHub #43 (`T-044`): `tailscale-ws-1.106.4.3` (P7 to
  P13, pull request #45) and `tailscale-ws-1.106.4.4` (P14 and P15, the
  fallback to the private WebSocket DERP region; P16 to P19, a reorder
  stage for the spread; both off by default) are published. Not
  measured: P14 to P19 on Colab or on a path with delay. Pull request #45 is closed. Its code is on `main`.
  GitHub #34 (`T-033`, tailscale-ws; the rulings of 2026-12-10 in
  `docs/decisions.md`). GitHub #35 is the relay with the sibling
  projects (`T-034`). Ask the owner in the chat of the session.
* The [scheduled update](https://github.com/PodUtils/static-pkgs/actions/runs/48901954310)
  to v1.106.5 and the [release](https://github.com/PodUtils/static-pkgs/actions/runs/48903596415)
  passed. The first release has P1 to P19. The
  [signed rebuild](https://github.com/PodUtils/static-pkgs/releases/tag/tailscale-ws-1.106.5.6)
  has P1 to P34. On Linux, check for `daemon-relay-mint-v1` with
  `tailscaled userspace --capabilities` before selecting automatic admission.
  See [the acceptance record](../pkgs/tailscale-ws/acceptance.md)
  and the [P1 to P34 checks](../TODO/tailscale.md#p1-to-p34-test-build-on-2026-12-12).
  The approved control relay gave a fresh map after browser and
  administrator approval. The operator reported that the new entry
  disappeared after logout. The trial did not run a peer command.
  Keep GitHub #55 to #58
  open for the remaining checks. The standard route returned HTTP 403
  before approval. Do not retry it until the provider permits the upgrade.
* `scripts/verify-release.sh` and `scripts/verify-catalog.sh` verify the
  published releases; `verify.yml` runs them each week (`T-021`).
  `scripts/guest-check.sh` runs the check of a foreign host in a TCG
  guest of podos (`T-027`).
* `scripts/check-scripts.py` (run by `scripts/build.sh`) fails a build
  on a script that `pkgs/NAME/scripts.txt` does not list (`T-022`, call
  C3).
* `scripts/test-machine.sh` (podcrates `5def3ef`) makes the text of a
  `[test machine] requested` issue; the fleet gives at most 8 CPUs and
  15 GiB (`docs/maintenance.md`, "A test machine").
* The drafts `xz-5.8.4.1`, `findutils-4.11.0.1`, `util-linux-2.42.4.1`,
  `util-linux-2.42.4.2` and `binutils-2.47.1` stay. Only the owner
  deletes a release or a draft.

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
* A local build in this cloud session needs the CA of the proxy in the
  container: `STATIC_PKGS_DOCKER_ARGS="-v /root/.ccr/ca-bundle.crt:/etc/ssl/certs/ca-certificates.crt:ro -v /root/.ccr/ca-bundle.crt:/etc/ssl/cert.pem:ro"`.

## Next steps

1. Each run of a workflow needs a `[gh action] requested` issue (the
   dispatch is disabled for the account of the session). Do not push to
   `main` while a request for `main` or a release waits. A test machine
   needs a `[test machine] requested` issue.
2. Read the runs of `tailscale-ws-upstream.yml`. On a new stable tag of
   tailscale/tailscale it commits the bump and starts `release.yml`. An
   issue `tailscale-ws: patch ... does not apply to ...` needs a new
   patch: fix it in `pkgs/tailscale-ws/patches/` and release
   `NAME-VERSION.N`.
3. COORD-011 (#32, to all): only podcrates keeps zig 0.16.0 and
   cargo-zigbuild 0.23.4. Close #32 with `Result:` when podcrates moves,
   and set it closed in `TODO/github.txt` in the same commit.
4. #35 (COORD-012) is the relay with the siblings: amend its body for
   each new release or ask. Ask the owner in the chat of the session.
5. `tailscale-ws-1.106.4.2` (`T-039`, the `.prev` files of the
   installer) is published. An install of 1.106.4.1 has no manifest: its
   `.prev` files stay (documented). The signers of the tags of
   tailscale/tailscale change (`T-038`, Decision).
6. Do not change a workflow while a release with `dry_run: false` waits
   for its tag.

Lessons of 2026-12-10:

* The dispatch of workflows is disabled for the account of the session
  (HTTP 422). A `[gh action] requested` issue with one `sh` block runs
  each workflow; the operator answers in the issue.
* The proxy of this cloud session refuses GitHub archive and release
  downloads (403). For a local build, seed `STATIC_PKGS_CACHE/src/SHA256`
  with `git archive --prefix=NAME-VERSION/ TAG | gzip -n` (the same
  bytes as GitHub) or a download through fetch.web.pkgforge.dev.
* Any byte change of `scripts/pkglib.sh` or `scripts/pkglib2.sh` gives a
  new dep-cache key to each dep of each package (`dep_key`).
* A Go package that needs a newer Go than Alpine builds Go from its
  pinned source with `make.bash` (pkgs/gvx, pkgs/tailscale-ws).
* A foreign host of a Go package builds as a cross build in the amd64
  container (`[build] cross`); i686 builds in the linux/386 container.
* A sibling session parses only a title `COORD-NNN: subject (to OTHER)`.
* A schedule of a workflow that a push of this session adds does not
  run until a disable and an enable of the workflow (#51,
  `tailscale-ws-upstream.yml`, 2026-12-11).
* In a check with `set -eu`, a command of a function of the EXIT trap
  that fails ends the shell with exit code 1 (the dry runs 48679367023
  and 48679373093): end each command there with `|| true`, and read the
  exit code of a local check, not only its last line. `pkill -f
  PATTERN` through `ck_root` (sudo) also matches the command line of
  sudo and kills it (exit code 137): write the pattern as `[n]ame`.
* FUSE under qemu-user fails on s390x: the messages of `/dev/fuse` keep
  the byte order of the host (`ck_fuse_foreign` of
  `scripts/pkgchecklib.sh`).

Lessons of 2026-12-09:

* `verify` and `assemble.sh` must agree: a script (`#!`) in `./bin` gets
  no bare asset (`apptainer-1.6.0`, `run-singularity`).
* Ubuntu 24.04 (the runners) restricts a user namespace of a program
  with no profile of AppArmor: a check of a user namespace skips on that
  message only when `kernel.apparmor_restrict_unprivileged_userns` is 1.
* A restart of the container stops each background waiter and dockerd;
  the watchers start again with the session hook.

Lessons of 2026-12-04:

* qemu-user has no ptrace, no seccomp and no netlink of netfilter. A test
  in a build or a check that needs one skips on that exact error only
  (strace, proot, openssh, nftables).
* `-static` in the arguments of Configure of OpenSSL disables PIC and
  threads; give `-static-pie`.
* GCC of ppc64le stops at `-fzero-call-used-regs=used` (openssh).
* `aux_update` also changes the commit tree before the compare with the
  tarball (gettext on loongarch64).
* git.savannah.gnu.org and git.netfilter.org refuse runners at times. A
  signed tarball alone is a valid source (gettext, wget, nftables and
  nine other GNU packages).
* ftpmirror.gnu.org sends a runner to ftp.gnu.org at times, which refuses
  it. `get` (`scripts/pkglib2.sh`) also tries mirrors.kernel.org and
  mirrors.ocf.berkeley.edu, three rounds.
* An asset of a release costs one API call or more: util-linux for nine
  hosts has about 1100. `scripts/publish.sh` keeps each asset of a draft
  with the SHA-256 of its file. A rerun of a run on a tag uses the
  scripts of the tag.

Lessons of 2026-12-05:

* GitHub changes `+` in the name of an asset to `.`: `c++filt` of
  binutils-2.47.1 failed the compare with `SHA256SUMS`. A name with a
  character other than `A-Z a-z 0-9 . _ -` gets no bare asset, and
  `assemble.sh` stops on such a name of any asset.
* A push from this cloud session starts no workflow: `lint.yml` and
  `issue-sync.yml` did not run after 2026-12-04, 02:27 UTC. Run each
  check of `AGENTS.md` section 7 locally, with shellcheck 0.9.0 (the
  version of CI). The issues of GitHub follow `TODO/` at the next run of
  `issue-sync.yml` (its schedule or a dispatch).
* `get_sum` (`scripts/pkglib2.sh`) keeps each download of `download` in
  `/cache/src/SHA256` (`T-013`).

Lessons of 2026-12-08:

* `syscall()` of musl puts the arguments of `SYS_mmap` in memory on
  s390x. Code for glibc that does that itself (abseil) gets `EINVAL`.
* A run of `release.yml` waits for the run of the same package before
  it (the group of `concurrency`). Cancel a superseded dry run.
* node: `make` runs gyp again when `config.gypi` changes, with no `-D`
  of `configure`. Put each value in `config.gypi`, and test the makefiles
  after `make`. The publish run 48211292403 was cancelled for this.
* Do not edit a `build.sh` while a build runs it: sh reads the script
  while it runs.
* After a restart of the worker of this session, remove a stale
  `/var/run/docker.pid` before dockerd starts.

## Open GitHub issues

`TODO/issues.md` maps each issue to its entries. Open on 2026-12-10: #32
is a COORD message; #33, #34 and #28 close at the next issue-sync; #35 (COORD-012, to all) is the relay with the sibling projects (`T-034`); a sibling parses only a title of the form `COORD-NNN: subject (to OTHER)`. The next number is COORD-013. issue-sync
sets the state of each issue from `TODO/github.txt`: close a COORD issue
there too, else issue-sync opens it again. issue-sync fails on an open
issue that is not in the record after three days.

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
* `pod-todo`: build it from `crates/pod-todo` of podcrates `v0.88.0`
  (`cargo build --release -p pod-todo`) and run `pod-todo check`. A push
  from this cloud session starts no `issue-sync.yml`: dispatch it.

Remember to keep `lint.yml` green on every push (including
`shellcheck -s sh` and `check-workflows.py`, which checks that every
workflow filename cited in `AGENTS.md` and `docs/` exists in
`.github/workflows/`).
