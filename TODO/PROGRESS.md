# Progress

`TODO/INDEX.md` holds 4 entries: 4 open, 0 partial, 0 blocked, 0 done.

## State

- `pkgs/qemu/` (`qemu-11.1.3`) is published and in use by
  `PodUtils/podcrates` and `PodUtils/podvm`.
- Agent tooling, `scripts/session-start.sh`, `.github/workflows/issue-sync.yml`,
  `docs/`, and `TODO/` work record are initialized.
- Open GitHub issue `#1` mapped to `T-001` to `T-004`.
- `PodUtils/podcrates` watcher and issue-sync pin: `v0.86.0` (`22d1a7557c982b8eb5bef5b8c0e030f5ac54f6ef`).

## Work order

1. `T-001`: Remove `qemu` hardcodes from `scripts/pkg.py` and
   `.github/workflows/release.yml`, and extract shared `ld -Map` to
   `linked.txt` helper from `pkgs/qemu/build.sh` (`GitHub #1`).
2. `T-002`: Switch release attestation to `SHA256SUMS.sigstore.json` and
   emit `release-index.json` (`GitHub #1`).
3. `T-003`: Publish release archives and digests to
   `ghcr.io/podutils/static-pkgs` (`GitHub #1`).
4. `T-004`: Add digest-pinned static musl recipes for `tmux`, `ripgrep`,
   `fd`, `jq`, `git`, `age`, `busybox`, `socat`, and `bubblewrap`
   (`GitHub #1`).

## Questions for the owner

None.
