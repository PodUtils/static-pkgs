# Progress

`TODO/INDEX.md` holds 19 entries: 0 open, 2 partial, 1 blocked, 16 done.

## State

- `pkgs/qemu/` (`qemu-11.1.3`) is published and in use by
  `PodUtils/podcrates` and `PodUtils/podvm`.
- `qemu-11.1.3.1` (`T-005`) and `node-26.14.0` (`T-006`) are published
  for `PodUtils/podvm#718`. COORD-001 (`#2`) gives their SHA-256.
- Agent tooling, `scripts/session-start.sh`, `.github/workflows/issue-sync.yml`,
  `docs/`, and `TODO/` work record are initialized.
- The devbox tools of `T-004` are published, each with
  `SHA256SUMS.sigstore.json` and the image
  `ghcr.io/podutils/static-pkgs:TAG`: `jq-1.8.2`, `busybox-1.38.0`,
  `socat-1.8.1.3`, `bubblewrap-0.13.1`, `tmux-3.8`, `age-1.4.0`,
  `ripgrep-16.0.0`, `fd-10.5.2`, `git-2.56.1`.
- GitHub issue `#1` (closed) mapped to `T-001` to `T-004`: each is done. Each
  release from `coreutils-9.12.1` has `release-index.json`.
- `PodUtils/podcrates` pins: the watchers at `v0.86.0`
  (`22d1a7557c982b8eb5bef5b8c0e030f5ac54f6ef`); `release.yml`, `lint.yml`
  and issue-sync at `v0.88.0` (`ccfca29070521af2dfc9c9be78b740c8642e022d`).

## Work order

1. `T-001` (done): Remove `qemu` hardcodes from `scripts/pkg.py` and
   `.github/workflows/release.yml`, and extract shared `ld -Map` to
   `linked.txt` helper from `pkgs/qemu/build.sh` (`GitHub #1`).
2. `T-005` (done): Add qemu-user for nine targets and qemu-system for riscv64,
   loongarch64, ppc64 and s390x to `qemu`, release `qemu-11.1.3.1`
   (`PodUtils/podvm#718`).
3. `T-006` (done): Add a fully static Node.js with JSPI, release `node-26.14.0`
   (`PodUtils/podvm#718`).
4. `T-002` (done): Switch release attestation to `SHA256SUMS.sigstore.json` and
   emit `release-index.json` (`GitHub #1`).
5. `T-003` (done): Publish release archives and digests to
   `ghcr.io/podutils/static-pkgs` (`GitHub #1`).
6. `T-004` (done): Add digest-pinned static musl recipes for `tmux`, `ripgrep`,
   `fd`, `jq`, `git`, `age`, `busybox`, `socat`, and `bubblewrap`
   (`GitHub #1`).
7. `T-007` (done): Add a static erofs-utils for podvm's rootless disk
   image, release `erofs-utils-1.9.4` (`PodUtils/podcrates#288`, COORD-163).
8. `T-008` (done): Test build of qemu-user with the persistent
   translation cache of podvm (`PodUtils/podvm#727`, COORD-282).
9. `T-009` (done): Test build of qemu-system-x86_64 with the PCID of
   x86 for TCG (`PodUtils/podvm#726`, COORD-281).
10. `T-015` (done): Survey the sibling projects.
11. `T-010` (done): Bare binary assets `BIN-ARCH-Linux-SET`.
12. `T-011` (done): The catalog of the tools, checked for drift.
13. `T-016` (done): The tools of the list of the owner (112 of 115 published).
14. `T-012` (done): Mirror an official static release.
15. `T-013` (partial): A shared build cache.
16. `T-017` (done): Rebuild the published tools with all their features.
17. `T-014` (partial): The nine hosts (qemu-user; loongarch64 from the
    Alpine minirootfs). 93 of 113 packages done; open: node for the
    other hosts (`docs/HANDOFF.md`, "Next steps").
18. `T-019` (done): A release survives the API limit of github.token.
19. `T-018` (blocked): qemu and cloud-hypervisor move to podos.

## Questions for the owner

None.
