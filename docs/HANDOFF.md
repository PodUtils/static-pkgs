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

State (2026-12-05, end of the session):

* 113 of the 116 tools of `catalog/tools.toml` are published. Each
  release from `coreutils-9.12.1` has `release-index.json` (`T-002`,
  done). `T-016` and `T-017` are done.
* `T-014`, the nine hosts (amd64, arm64, i686, armv7, armv6, riscv64,
  ppc64le, s390x, loongarch64): 93 of the 113 packages build for the
  nine hosts, and their releases are published. The others: 14 mirrors
  (the hosts of upstream), proot (the hosts of upstream), virtiofsd (the
  six 64-bit hosts), qemu-pcache and qemu-pcid (test builds), qemu
  (`T-018`) and node (open: amd64 and arm64 only).
* `T-019` is done: `scripts/publish.sh` retries the calls of the API and
  finishes the draft of a failed publish (wave 2a passed).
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
* A local build in this cloud session needs the CA of the proxy in the
  container: `STATIC_PKGS_DOCKER_ARGS="-v /root/.ccr/ca-bundle.crt:/etc/ssl/certs/ca-certificates.crt:ro -v /root/.ccr/ca-bundle.crt:/etc/ssl/cert.pem:ro"`.

## Next steps

1. Dispatch: this session has no dispatch rights. It asks the operator
   by a `[gh action] requested` issue (`docs/maintenance.md`): #9 to #15
   ran (closed), #16 to #18 too. #19 (four dry runs of kmod and less
   for the dep cache) can still be open at the start of the next
   session: read its comments. When the operator wrote "Block ended",
   thank the operator (with the footer), close it, and read the run of
   the second dry run of less (the lines `the prefix from the dep
   cache`). Do not push to `main` while a request is open.
2. Published on 2026-12-04 and in `catalog/tools.toml`: wave 2b, the
   seven mirrors, git, busybox and erofs-utils `.2`, openssh, strace,
   fuse, fuse3, fuse-exfat, fuse-overlayfs, squashfs-tools-ng, proot.
3. Published on 2026-12-04 (#12 to #15): wget, nftables, gettext,
   slirp4netns, passt, openvpn, xclip, xdotool, xorriso and netcat (each
   `.1`), util-linux-2.42.4.3 (bare programs a to l) and
   util-linux-m-z-2.42.4 (m to z). A release of GitHub holds at most 1000
   assets: `bare` and `variant-of` of `pkg.toml` split them
   (`docs/decisions.md`, "Bare assets over 1000").
4. The drafts util-linux-2.42.4.1, util-linux-2.42.4.2, xz-5.8.4.1 and
   findutils-4.11.0.1 stay: a later release replaces each.
5. Published on 2026-12-05 (#16 to #18): wave 3, the host loongarch64
   for dwarfs, age, fd, ripgrep, bubblewrap, tmux and socat, and the
   nine hosts for vim, binutils (`2.47.2`), skopeo, swtpm, python3,
   virtiofsd (six hosts) and gdb. The draft binutils-2.47.1 stays (the
   `+` of `c++filt`, below).
6. `T-013`: the download cache and the cache of the dep prefixes are
   done. The dry runs of #19 measure it: the second dry run of kmod takes
   its four deps from the cache on each of the nine hosts, and its build
   jobs take 0 to 2 minutes (the first run: 1 to 12 minutes). When the
   second dry run of less passes too, set `T-013` to done
   (`TODO/tools.md`, `TODO/INDEX.md`, `TODO/PROGRESS.md`).
7. Next: node for the other hosts (`T-014`). Only podvm asks for node
   (COORD-277), on amd64 and arm64. A build of V8 under qemu-user can go
   past the 300 minutes of the build job: measure one host with a dry
   run first, else a cross build, or ask the owner if it is necessary.
8. Then `T-018` (blocked on podos) and the issues of podcrates
   (#8, COORD-007).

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
  not run. A push from this cloud session starts no `issue-sync.yml`
  (above).

Remember to keep `lint.yml` green on every push (including
`shellcheck -s sh` and `check-workflows.py`, which checks that every
workflow filename cited in `AGENTS.md` and `docs/` exists in
`.github/workflows/`).
