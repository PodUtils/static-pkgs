# Progress

`TODO/INDEX.md` holds 27 entries: 9 open, 1 partial, 0 blocked, 17 done.

## State

- 113 of the 116 tools of `catalog/tools.toml` are published. Each
  release from `coreutils-9.12.1` has `release-index.json` and
  `SHA256SUMS.sigstore.json`. `qemu-11.1.3` and `qemu-11.1.3.1` are in
  use by `PodUtils/podcrates` and `PodUtils/podvm`.
- 93 of the 113 packages build for the nine hosts.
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
2. `T-020` (open): Re-release node, cargo-deny and incus with
   `release-index.json`, bare assets and the Sigstore bundle (GitHub #22,
   #24).
3. `T-018` (open): qemu, qemu-pcache, qemu-pcid and cloud-hypervisor move
   to podos (`podos-20261204-36fdae2`).
4. `T-023` (open): `parallel` of moreutils loses output (GitHub #23).
5. `T-024` (open): pasta fails as root (GitHub #27).
6. `T-022` (open): Interpreter scripts in the archives (GitHub #21).
7. `T-021` (open): Verify each published release (GitHub #25).
8. `T-025` (open): The versions of zig, cargo-zigbuild and cargo-deny of
   the siblings; cargo-nextest (GitHub #20).
9. `T-027` (open): The kernel features of the foreign hosts outside
   qemu-user (GitHub #26).
10. `T-026` (open): The post-quantum state of openssl, openssh, dropbear
    and curl (`PodUtils/podcrates#294`).

## Questions for the owner

None.
