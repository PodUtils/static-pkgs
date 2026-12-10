# Progress

`TODO/INDEX.md` holds 39 entries: 0 open, 1 partial, 0 blocked, 38 done.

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
  The fix of the installer (`T-039`) is on `main`; it ships as
  `tailscale-ws-1.106.4.2` after its dry run.
- The done entries stay in `TODO/INDEX.md` and in their area files.

## Work order

1. `T-034` (partial): The relay with the sibling projects (GitHub #35).
   Amend its body when a release or an ask changes.

Each other entry is done. Read the watchers and the issues of PodUtils
for new asks.

## Questions for the owner

None.
