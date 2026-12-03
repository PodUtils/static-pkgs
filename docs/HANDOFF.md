# Session handoff

## Current state

`static-pkgs` builds each package of `pkgs/` (11 packages) in a
digest-pinned Alpine container and publishes it from `release.yml`. A run
on `main` with `dry_run: false` builds, checks the image, pushes the tag
and starts the run on the tag; that run signs `SHA256SUMS`
(`SHA256SUMS.sigstore.json`), makes the release, and pushes
`ghcr.io/podutils/static-pkgs:TAG` (`README.md`, "Make a release").

Published: `qemu-11.1.3`, `qemu-11.1.3.1`, `node-26.14.0` (these three
with `.attestation.jsonl`), and the devbox tools of `T-004` with the
signature and the image: `jq-1.8.2`, `busybox-1.38.0`, `socat-1.8.1.3`,
`bubblewrap-0.13.1`, `tmux-3.8`, `age-1.4.0`, `ripgrep-16.0.0`,
`fd-10.5.2`, `git-2.56.1`; and `erofs-utils-1.9.4` for podvm (`T-007`,
COORD-004). The test build `qemu-pcache` (`T-008`, COORD-005) is a
workflow artifact, not a release. So is `qemu-pcid` (`T-009`, COORD-006).

Only `T-002` is not done: `release-index.json` waits for COORD-002 (`#3`),
the ask to podcrates to accept the tags `NAME-VERSION`.

## Open GitHub issues

| Issue | Kind | Subject | Entries |
| --- | --- | --- | --- |
| #1 | report | Generalize build/release pipeline beyond qemu and add attested static musl devbox tool recipes | `T-001` to `T-004` |
| #3 | coord | COORD-002: release-index.v1 and pod-release: accept the tags NAME-VERSION of static-pkgs (to podcrates) | `T-002` |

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
