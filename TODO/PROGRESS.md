# Progress

`TODO/INDEX.md` holds 31 entries: 4 open, 2 partial, 0 blocked, 25 done.

## State

- 113 of the 119 tools of `catalog/tools.toml` are published. Each
  release from `coreutils-9.12.1` has `release-index.json` and
  `SHA256SUMS.sigstore.json`. `qemu-11.1.3` and `qemu-11.1.3.1` are in
  use by `PodUtils/podcrates` and `PodUtils/podvm`.
- 93 of the 116 packages build for the nine hosts.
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
3. `T-029` (open): Apptainer, no setuid and relocatable, and its helpers
   squashfuse, gocryptfs and fuse2fs of e2fsprogs. The recipes pass on
   amd64; next the dry runs of the nine hosts.
4. `T-028` (open): node with the Temporal API (Rust).
5. `T-030` (open): archivemount-ng, for tar images of Apptainer.
6. `T-031` (open): PRoot of rootless-containers, for an unprivileged
   build of Apptainer.

## Questions for the owner

None.
