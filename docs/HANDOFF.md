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

State (2026-12-09):

* 118 of the 121 tools of `catalog/tools.toml` are published. Each
  current release but `node-26.14.0` has `release-index.json`,
  `SHA256SUMS.sigstore.json` and its bare assets. qemu, qemu-pcache,
  qemu-pcid and cloud-hypervisor have `moved-to = "PodUtils/podos"`
  (`T-018`): `release.yml` refuses a non-dry run of them, and `verify`
  gives their old releases the state `frozen`.
* `T-014`, `T-020`, `T-028`: `node-26.14.0.1` (the cross build of the six
  foreign hosts, and the Temporal API with rust of Alpine) is on `main`.
  The dry run 48228598987 passed the nine hosts (s390x: no simulator,
  Intl and `temporal yes`). The publish run 48272430250 started at the
  end of the session. The publish run 48211292403 was cancelled before its
  tag: the gyp rerun lost `-Dv8_host_byteorder=big` of s390x (lessons).
* `T-029` is done: `apptainer-1.6.0` (no setuid, relocatable) and its
  helpers `squashfuse-0.6.5`, `gocryptfs-2.7.0` and `e2fsprogs-1.47.4.2`
  (fuse2fs) are published for the nine hosts.
* `T-030`, `T-031`: `archivemount-1.3` (nine hosts) and
  `proot-rootless-5.4.0.4` (five hosts) are published.
  `apptainer-1.6.0.1` links them (`libexec/apptainer/bin/proot` to
  `proot-rootless`, and `archivemount`); its dry run 48254051370 passed
  the nine hosts, and the publish run 48272424251 started at the end of
  the session.
* Released on 2026-12-08 and 2026-12-09: `moreutils-0.70.2` (`T-023`),
  `passt-2026.10.02.2` (`T-024`), `cargo-deny-0.22.2.1`,
  `incus-7.7.0.1` (`T-020`), for `T-022` `git-2.56.1.3`,
  `wireguard-tools-1.0.20260223.2`, `xclip-0.13.2`, `gdb-18.1.2`,
  `findutils-4.11.0.3`, and for `T-029` to `T-031` the six releases
  above.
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

1. Dispatch directly (the probe passed). A test machine needs a
   `[test machine] requested` issue.
2. `node-26.14.0.1`: read the publish run 48272430250 and the run on its
   tag. If they passed, set `release =
   "node-26.14.0.1"` in `catalog/tools.toml`, render `README.md`, set
   `T-014`, `T-020` and `T-028` to done, and amend #28. issue-sync then
   closes #22 and #24.
3. `apptainer-1.6.0.1`: read the publish run 48272424251 and the run on
   its tag. If they passed, set the catalog, and set `T-030` and `T-031`
   to done. Then run `scripts/verify-release.sh` on both new releases.
4. The COORD issue #32 (to all) waits for podssh and podnet, and for
   the zig and cargo-zigbuild part of podcrates. Read the watchers.
5. #28 (tracker) lists each open issue of PodUtils that concerns
   static-pkgs. Amend its body when a state changes. Close a COORD
   issue in `TODO/github.txt` too.
6. Not measured for Apptainer: `--net` (root only; the CNI plugins need
   iptables), `--fakeroot` with `/etc/subuid`, and exec on the foreign
   hosts.
7. Do not change a workflow while a release with `dry_run: false` waits
   for its tag.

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

`TODO/issues.md` maps each issue to its entries. Open on 2026-12-09: #22
and #24 wait for `node-26.14.0.1`; #28 is the tracker; #32 is a COORD
message. issue-sync sets the state of each issue from `TODO/github.txt`:
close a COORD issue there too, else issue-sync opens it again.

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
