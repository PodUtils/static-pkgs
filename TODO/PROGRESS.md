# Progress

`TODO/INDEX.md` holds 31 entries: 1 open, 4 partial, 0 blocked, 26 done.

## State

- 118 of the 121 tools of `catalog/tools.toml` are published. Each
  release from `coreutils-9.12.1` has `release-index.json` and
  `SHA256SUMS.sigstore.json`. `qemu-11.1.3` and `qemu-11.1.3.1` are in
  use by `PodUtils/podcrates` and `PodUtils/podvm`.
- 93 of the 118 packages build for the nine hosts.
- qemu, qemu-pcache, qemu-pcid and cloud-hypervisor have `moved-to`:
  podos makes their releases (`T-018`).
- The download cache and the cache of the dep prefixes work.
- `PodUtils/podcrates` pins: the watchers at `v0.86.0`
  (`22d1a7557c982b8eb5bef5b8c0e030f5ac54f6ef`); `release.yml`, `lint.yml`
  and issue-sync at `v0.88.0` (`ccfca29070521af2dfc9c9be78b740c8642e022d`).
- GitHub #28 catalogues the open issues of PodUtils that concern
  static-pkgs, and the state of each.
- The done entries stay in `TODO/INDEX.md` and in their area files.

## Work order

1. `T-014` (partial): The nine hosts. Open: node for the other hosts
   (cross build).
2. `T-020` (partial): Re-release node, cargo-deny and incus with
   `release-index.json`, bare assets and the Sigstore bundle (GitHub #22,
   #24).
3. `T-028` (open): node with the Temporal API (Rust). It is on `main`;
   the dry run 48228598987 of `node-26.14.0.1` passed the nine hosts; the
   publish run 48272430250 runs.
4. `T-030` (partial): archivemount-ng, for tar images of Apptainer
   (`pkgs/archivemount`, 1.3 for upstream 1c). `archivemount-1.3` is
   published; `apptainer-1.6.0.1` links it (the publish run 48272424251).
5. `T-031` (partial): PRoot of rootless-containers
   (`pkgs/proot-rootless`), for an unprivileged build of Apptainer.
   `proot-rootless-5.4.0.4` is published; `apptainer-1.6.0.1` links it.

## Questions for the owner

None.
