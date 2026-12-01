# Index

Each entry of the work record, one row each, sorted by id. The entry is in
the area file that its row links.

`TODO/PROGRESS.md` has the only work order. `TODO/RULES.md` gives the
rules of the record. `TODO/issues.md` maps each GitHub issue to its
entries.

## Values

**Priority.**

- **P0**: correctness fails, data is lost, or the process stops.
- **P1**: pipeline foundation or owner-mandated release format.
- **P2**: package recipes or secondary release channel.
- **P3**: follow-on improvement.

**Effort.** S is less than one day. M is some days. L is one week.

**Status.** `open`, `partial`, `blocked`, or `done` (`TODO/RULES.md`).

**Milestone.** `M0` to `M3`, as in `TODO/ROADMAP.md`.

**Category.** `defect`, `feature`, `measurement`, `release`, `chore`,
`research`, or `docs`.

## Entries

**4 entries: 4 open, 0 partial, 0 blocked, 0 done.**

| Priority | open | partial | blocked | done | total |
| --- | --- | --- | --- | --- | --- |
| P0 | 0 | 0 | 0 | 0 | 0 |
| P1 | 2 | 0 | 0 | 0 | 2 |
| P2 | 2 | 0 | 0 | 0 | 2 |
| P3 | 0 | 0 | 0 | 0 | 0 |
| **All** | 4 | 0 | 0 | 0 | 4 |

| ID | Priority | Effort | Milestone | Category | Status | Item |
| --- | --- | --- | --- | --- | --- | --- |
| [T-001](pipeline.md) | P1 | M | M0 | feature | open | Remove qemu hardcodes from pkg.py and release.yml and share ld -Map linked.txt helper (GitHub #1) |
| [T-002](pipeline.md) | P1 | M | M1 | feature | open | Switch release attestation to SHA256SUMS.sigstore.json and emit release-index.json (GitHub #1) |
| [T-003](pipeline.md) | P2 | M | M1 | feature | open | Publish static package archives and digests to ghcr.io/podutils/static-pkgs (GitHub #1) |
| [T-004](pipeline.md) | P2 | L | M2 | feature | open | Add digest-pinned static musl devbox tool recipes for x86_64 and aarch64 (GitHub #1) |
