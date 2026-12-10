# Progress

`TODO/INDEX.md` holds 34 entries: 2 open, 1 partial, 0 blocked, 31 done.

## State

- 118 of the 121 tools of `catalog/tools.toml` are published. Each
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
  static-pkgs. GitHub #35 is the relay of questions to the operator.
- The done entries stay in `TODO/INDEX.md` and in their area files.

## Work order

1. `T-033` (open): A patched static Tailscale, tailscale-ws (GitHub #34).
   The owner puts it first (2026-12-10). First step: linux hosts,
   patches P1 to P6. The Windows target, the signing keys and the
   automatic rebuild wait for the owner (Q-001 to Q-003).
2. `T-032` (open): A static rungvx of gvx with five patches (GitHub #33).
3. `T-034` (partial): The relay with the operator (GitHub #35).

## Questions for the owner

- Q-001 (GitHub #35, T-033): GitHub #34 asks for a rebuild and a
  publish on each release of upstream, with no human. The ruling
  "Publish" (2026-12-02) permits a publish after a passed dry run of a
  session. Is a scheduled publish with no session permitted?
- Q-002 (GitHub #35, T-033): GitHub #34 asks for windows-amd64 assets.
  `release.yml` and `check-static.sh` know ELF hosts only. Is Windows a
  host of static-pkgs, and which check replaces `check-static.sh`?
- Q-003 (GitHub #35, T-033): GitHub #34 asks for minisign and
  Authenticode signatures. These need keys that are not
  `github.token`. Who holds the keys, and does a secret of the
  repository hold them?
- Q-004 (GitHub #35): The dispatch probe failed on 2026-12-10 (HTTP 422,
  "Actions has been disabled for this user"). Each run now needs a
  `[gh action] requested` issue. Can the owner enable the dispatch of
  workflows for the account of the session?
