# Progress

`TODO/INDEX.md` holds 6 entries: 0 open, 3 partial, 0 blocked, 3 done.

## State

- `pkgs/qemu/` (`qemu-11.1.3`) is published and in use by
  `PodUtils/podcrates` and `PodUtils/podvm`.
- `qemu-11.1.3.1` (`T-005`) and `node-26.14.0` (`T-006`) are published
  for `PodUtils/podvm#718`. COORD-001 (`#2`) gives their SHA-256.
- Agent tooling, `scripts/session-start.sh`, `.github/workflows/issue-sync.yml`,
  `docs/`, and `TODO/` work record are initialized.
- Open GitHub issue `#1` mapped to `T-001` to `T-004`.
- `PodUtils/podcrates` watcher and issue-sync pin: `v0.86.0` (`22d1a7557c982b8eb5bef5b8c0e030f5ac54f6ef`).

## Work order

1. `T-001` (done): Remove `qemu` hardcodes from `scripts/pkg.py` and
   `.github/workflows/release.yml`, and extract shared `ld -Map` to
   `linked.txt` helper from `pkgs/qemu/build.sh` (`GitHub #1`).
2. `T-005` (done): Add qemu-user for nine targets and qemu-system for riscv64,
   loongarch64, ppc64 and s390x to `qemu`, release `qemu-11.1.3.1`
   (`PodUtils/podvm#718`).
3. `T-006` (done): Add a fully static Node.js with JSPI, release `node-26.14.0`
   (`PodUtils/podvm#718`).
4. `T-002` (partial; `release-index.json` waits for COORD-002): Switch release attestation to `SHA256SUMS.sigstore.json` and
   emit `release-index.json` (`GitHub #1`).
5. `T-003` (partial): Publish release archives and digests to
   `ghcr.io/podutils/static-pkgs` (`GitHub #1`).
6. `T-004` (partial): Add digest-pinned static musl recipes for `tmux`, `ripgrep`,
   `fd`, `jq`, `git`, `age`, `busybox`, `socat`, and `bubblewrap`
   (`GitHub #1`).

## Questions for the owner

None.
