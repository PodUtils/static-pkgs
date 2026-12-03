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

**9 entries: 0 open, 1 partial, 1 blocked, 7 done.**

| Priority | open | partial | blocked | done | total |
| --- | --- | --- | --- | --- | --- |
| P0 | 0 | 0 | 0 | 0 | 0 |
| P1 | 0 | 1 | 1 | 5 | 7 |
| P2 | 0 | 0 | 0 | 2 | 2 |
| P3 | 0 | 0 | 0 | 0 | 0 |
| **All** | 0 | 1 | 1 | 7 | 9 |

| ID | Priority | Effort | Milestone | Category | Status | Item |
| --- | --- | --- | --- | --- | --- | --- |
| [T-001](pipeline.md) | P1 | M | M0 | feature | done | Remove qemu hardcodes from pkg.py and release.yml and share ld -Map linked.txt helper (GitHub #1) |
| [T-002](pipeline.md) | P1 | M | M1 | feature | blocked | Switch release attestation to SHA256SUMS.sigstore.json and emit release-index.json (GitHub #1) |
| [T-003](pipeline.md) | P2 | M | M1 | feature | done | Publish static package archives and digests to ghcr.io/podutils/static-pkgs (GitHub #1) |
| [T-004](pipeline.md) | P2 | L | M2 | feature | done | Add digest-pinned static musl devbox tool recipes for x86_64 and aarch64 (GitHub #1) |
| [T-005](podvm.md) | P1 | S | M2 | feature | done | Add qemu-user for nine targets and qemu-system for riscv64, loongarch64, ppc64 and s390x to qemu (PodUtils/podvm#718) |
| [T-006](podvm.md) | P1 | M | M2 | feature | done | Add a fully static Node.js with JSPI for linux-amd64 and linux-arm64 (PodUtils/podvm#718) |
| [T-007](podvm.md) | P1 | S | M2 | feature | done | Add a static erofs-utils (mkfs.erofs --tar=f) for linux-amd64 and linux-arm64 (PodUtils/podcrates#288) |
| [T-008](podvm.md) | P1 | S | M2 | feature | done | Test build of qemu-user with the persistent translation cache of podvm (PodUtils/podvm#727) |
| [T-009](podvm.md) | P1 | S | M2 | feature | partial | Test build of qemu-system-x86_64 with the PCID of x86 for TCG (PodUtils/podvm#726) |
