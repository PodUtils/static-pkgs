# Progress

`TODO/INDEX.md` holds 38 entries: 3 open, 2 partial, 0 blocked, 33 done.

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
- The done entries stay in `TODO/INDEX.md` and in their area files.

## Work order

1. `T-033` (partial): A patched static Tailscale, tailscale-ws (GitHub #34).
   The owner puts it first (2026-12-10). Steps: the linux hosts with
   patches P1 to P6; windows-amd64 with the installer; the scheduled
   publish on each tag of upstream; Sigstore only (`docs/decisions.md`,
   2026-12-10). `tailscale-ws-1.106.4` (linux amd64, arm64) is
   published (2026-12-10). The scheduled
   publish (`tailscale-ws-upstream.yml`) is on `main`. The Windows step
   (windows-amd64, `scripts/check-pe.py`, the NSIS installer) is on
   `main` and ships as `tailscale-ws-1.106.4.1` after its dry run.
   `T-036` runs the Windows programs in the check.
2. `T-036` (open): Run the Windows programs of tailscale-ws in the check.
3. `T-038` (open): Check the SSH signatures of the other SSH-signed tags. gvx has it.
4. `T-037` (open): The notes name no signer for a tarball with no signature.
5. `T-034` (partial): The relay with the sibling projects (GitHub #35).

## Questions for the owner

None.
