# Progress

`TODO/INDEX.md` holds 51 entries: 0 open, 6 partial, 0 blocked, 45 done.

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
- `tailscale-ws-1.106.4.4` (P1 to P19, GitHub #43) is published
  (2026-12-11).
- `uml-utilities-20070815`, `ntfs-3g-2026.11.30`, `libnbd-1.24.4` and
  `criu-4.3.1` (GitHub #42) are published (2026-12-11).
  `tailscale-ws-1.106.4.2` (the fix of the installer, `T-039`) is
  published (2026-12-10).
- [tailscale-ws-1.106.5.6](https://github.com/PodUtils/static-pkgs/releases/tag/tailscale-ws-1.106.5.6)
  has P1 to P34. See the [release checks](tailscale.md#signed-release-110656).
- The done entries stay in `TODO/INDEX.md` and in their area files.

## Work order

1. `T-034` (partial): The relay with the sibling projects (GitHub #35).
   Amend its body when a release or an ask changes.

2. `T-046` to `T-050` (partial). Run live checks on approved routes.
   See `TODO/tailscale.md` and `pkgs/tailscale-ws/acceptance.md`.
   Keep the usual daemon and the stock mirror.

Read the watchers and the issues of PodUtils for new requests. Measure
P14 to P19 on Colab or on a path with delay before a change to the
default for spread and reorder.

## Questions for the owner

None.
