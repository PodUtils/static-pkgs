# Session handoff

## Current state

`static-pkgs` builds each package of `pkgs/` in a digest-pinned Alpine
container (`scripts/pkg.py`, `scripts/build.sh`, `scripts/assemble.sh`,
`scripts/link-inputs.py`, `.github/workflows/release.yml`; `T-001` is
done). `qemu-11.1.3` is published and pinned by `PodUtils/podcrates`.
The packages `qemu` (16 binaries: 6 system emulators, 9 user-mode
emulators, `qemu-img`; release `qemu-11.1.3.1`, `T-005`) and `node`
(Node.js 26.14.0, `T-006`) pass their builds and checks (`T-005`: dry
run 46835667231; `T-006`: a local build on `linux-amd64`, dry run
46836608510 runs). They are not published:
the owner must answer Q1 of `TODO/PROGRESS.md`. Agent tooling, `scripts/session-start.sh`
(pinned to `PodUtils/podcrates` `v0.86.0`), `.github/workflows/issue-sync.yml`,
`docs/`, and `TODO/` are initialized and verified.

## Open GitHub issues

| Issue | Kind | Subject | Entries |
| --- | --- | --- | --- |
| #1 | report | Generalize build/release pipeline beyond qemu and add attested static musl devbox tool recipes | `T-001` to `T-004` |
| #2 | coord | COORD-001: the answer to `PodUtils/podvm#718` (to podvm) | `T-005`, `T-006` |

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
5. Read Q1 in `TODO/PROGRESS.md`. When the owner allows it, publish
   `qemu-11.1.3.1` and `node-26.14.0` (`release.yml`, `dry_run: false`),
   and amend the body of issue #2. Then do `T-002`
   (`SHA256SUMS.sigstore.json` + `release-index.json`), `T-003`
   (`ghcr.io/podutils/static-pkgs`), and `T-004` (devbox tool recipes).

## Upstream assets in PodUtils/podcrates (v0.86.0)

* `PodUtils/podcrates:scripts/check-static.sh` (static ELF verification)
* `PodUtils/podcrates:scripts/check-workflows.py` (workflow policy lint)
* `PodUtils/podcrates:scripts/release-index.py` and
  `PodUtils/podcrates:schemas/release-index.v1.schema.json`
  (`release-index.json` format for `pod-release`, `pods`, and `podinit`)
* `pod-release` verifier (expects `SHA256SUMS.sigstore.json`)

## Open blockers and questions

* Q1 (`TODO/PROGRESS.md`): the permission check of the session refused
  the dispatch of `release.yml` with `dry_run: false`. `T-005` and the
  publish of `T-006` wait for the owner.
* The session cannot amend `PodUtils/podvm#718` (no write access to
  podvm). Issue #2 (COORD-001) holds the answer.
* `runs.py` of the watchers logs `HTTP 403` for
  `repos/PodUtils/static-pkgs/actions/runs` in a cloud session. Query a
  run with `gh api` instead.
* `pod-todo` is not installed in the cloud session; `pod-todo check` did
  not run. `issue-sync.yml` passes on each push.

Remember to keep `lint.yml` green on every push (including
`shellcheck -s sh` and `check-workflows.py`, which checks that every
workflow filename cited in `AGENTS.md` and `docs/` exists in
`.github/workflows/`).
