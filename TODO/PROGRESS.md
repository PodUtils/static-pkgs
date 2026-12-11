# Progress

`TODO/INDEX.md` holds 44 entries: 0 open, 3 partial, 0 blocked, 41 done.

## State

- 120 of the 123 tools of `catalog/tools.toml` are published. Each
  current release has `release-index.json` and
  `SHA256SUMS.sigstore.json`. `node-26.14.0.1` and `apptainer-1.6.0.1`
  are published (2026-12-09); `scripts/verify-release.sh` gives 0
  faults for each. `qemu-11.1.3` and `qemu-11.1.3.1` are in use by
  `PodUtils/podcrates` and `PodUtils/podvm`.
- qemu, qemu-pcache, qemu-pcid and cloud-hypervisor have `moved-to`:
  podos makes their releases (`T-018`).
- `PodUtils/podcrates` pins: the watchers at `v0.86.0`
  (`22d1a7557c982b8eb5bef5b8c0e030f5ac54f6ef`); `release.yml`, `lint.yml`
  and issue-sync at `v0.88.0` (`ccfca29070521af2dfc9c9be78b740c8642e022d`).
- GitHub #28 catalogues the open issues of PodUtils that concern
  static-pkgs. GitHub #35 is the relay with the sibling projects.
- `tailscale-ws-1.106.4.1` (nine Linux hosts and windows-amd64 with the
  installer) and `gvx-0.37.10002026120700` are published (2026-12-10).
  `tailscale-ws-upstream.yml` publishes each new stable tag of upstream.
- `uml-utilities-20070815`, `ntfs-3g-2026.11.30` and `libnbd-1.24.4`
  (GitHub #42) are published (2026-12-11).
  `tailscale-ws-1.106.4.2` (the fix of the installer, `T-039`) is
  published (2026-12-10).
- The done entries stay in `TODO/INDEX.md` and in their area files.

## Work order

1. `T-044` (partial): tailscale-ws P7 to P13, the UDP receive path with
   a capped SO_RCVBUF (GitHub #43). `tailscale-ws-1.106.4.3` (P7 to P13,
   pull request #45) is published (2026-12-11). P14 and P15 (the fallback
   to the private WebSocket DERP region, `TS_DERP_WS_FALLBACK`, off by
   default) are on `main` for `tailscale-ws-1.106.4.4`; then more than one
   socket for one peer pair. Tailscale first (the owner, 2026-12-10). The
   owner chose pull request #45 (P7 to P11) as `tailscale-ws-1.106.4.3`;
   then the fallback to the private WebSocket DERP region, then more than
   one socket for one peer pair (`docs/decisions.md`, 2026-12-10).
2. `T-043` (partial): A static criu 4.3.1 (GitHub #42): amd64, arm64,
   armv7, armv6 and riscv64 build and pass their checks (local); i686,
   ppc64le, s390x and loongarch64 cannot build (T-043). It waits for a
   dry run.
3. `T-034` (partial): The relay with the sibling projects (GitHub #35).
   Amend its body when a release or an ask changes.

## Questions for the owner

None.
