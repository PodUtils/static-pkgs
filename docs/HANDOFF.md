# Session handoff

## Current state

`static-pkgs` has a working digest-pinned Alpine static musl build and
release pipeline for `qemu` (`pkgs/qemu/`, `scripts/pkg.py`,
`scripts/build.sh`, `scripts/assemble.sh`, `.github/workflows/lint.yml`,
`.github/workflows/release.yml`), with `qemu-11.1.3` published and pinned
by `PodUtils/podcrates`. Agent tooling, `scripts/session-start.sh`
(pinned to `PodUtils/podcrates` `v0.86.0`), `.github/workflows/issue-sync.yml`,
`docs/`, and `TODO/` are initialized and verified.

## Open GitHub issues

| Issue | Kind | Subject | Entries |
| --- | --- | --- | --- |
| #1 | report | Generalize build/release pipeline beyond qemu and add attested static musl devbox tool recipes | `T-001` to `T-004` |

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
5. Start with `T-001` in `TODO/pipeline.md` (remove `qemu` hardcodes in
   `scripts/pkg.py` and `.github/workflows/release.yml`, extract shared
   `ld -Map` to `linked.txt` helper from `pkgs/qemu/build.sh`), then
   `T-002` (`SHA256SUMS.sigstore.json` + `release-index.json`), `T-003`
   (`ghcr.io/podutils/static-pkgs`), and `T-004` (devbox tool recipes).

## Upstream assets in PodUtils/podcrates (v0.86.0)

* `PodUtils/podcrates:scripts/check-static.sh` (static ELF verification)
* `PodUtils/podcrates:scripts/check-workflows.py` (workflow policy lint)
* `PodUtils/podcrates:scripts/release-index.py` and
  `PodUtils/podcrates:schemas/release-index.v1.schema.json`
  (`release-index.json` format for `pod-release`, `pods`, and `podinit`)
* `pod-release` verifier (expects `SHA256SUMS.sigstore.json`)

## Open blockers and questions

None. All entries (`T-001` to `T-004`) are `open` and ready for
implementation. Remember to keep `lint.yml` green on every push (including
`shellcheck -s sh` and `check-workflows.py`, which checks that every
workflow filename cited in `AGENTS.md` and `docs/` exists in
`.github/workflows/`).
