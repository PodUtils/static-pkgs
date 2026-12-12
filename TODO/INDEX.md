# Index

Each entry of the work record, one row each, sorted by id. The entry is in
the area file that its row links.

`TODO/PROGRESS.md` has the only work order. `TODO/RULES.md` gives the
rules of the record. `TODO/issues.md` maps each GitHub issue to its
entries.

## Values

**Priority.**

- **P0**: correctness fails, data is lost, or the process stops.
- **P1**: pipeline foundation or owner-mandated release format.
- **P2**: package recipes or secondary release channel.
- **P3**: follow-on improvement.

**Effort.** S is less than one day. M is some days. L is one week.

**Status.** `open`, `partial`, `blocked`, or `done` (`TODO/RULES.md`).

**Milestone.** `M0` to `M3`, as in `TODO/ROADMAP.md`.

**Category.** `defect`, `feature`, `measurement`, `release`, `chore`,
`research`, or `docs`.

## Entries

**51 entries: 0 open, 6 partial, 0 blocked, 45 done.**

| Priority | open | partial | blocked | done | total |
| --- | --- | --- | --- | --- | --- |
| P0 | 0 | 0 | 0 | 0 | 0 |
| P1 | 0 | 0 | 0 | 10 | 10 |
| P2 | 0 | 5 | 0 | 23 | 28 |
| P3 | 0 | 1 | 0 | 12 | 13 |
| **All** | 0 | 6 | 0 | 45 | 51 |

| ID | Priority | Effort | Milestone | Category | Status | Item |
| --- | --- | --- | --- | --- | --- | --- |
| [T-001](pipeline.md) | P1 | M | M0 | feature | done | Remove qemu hardcodes from pkg.py and release.yml and share ld -Map linked.txt helper (GitHub #1) |
| [T-002](pipeline.md) | P1 | M | M1 | feature | done | Switch release attestation to SHA256SUMS.sigstore.json and emit release-index.json (GitHub #1) |
| [T-003](pipeline.md) | P2 | M | M1 | feature | done | Publish static package archives and digests to ghcr.io/podutils/static-pkgs (GitHub #1) |
| [T-004](pipeline.md) | P2 | L | M2 | feature | done | Add digest-pinned static musl devbox tool recipes for x86_64 and aarch64 (GitHub #1) |
| [T-005](podvm.md) | P1 | S | M2 | feature | done | Add qemu-user for nine targets and qemu-system for riscv64, loongarch64, ppc64 and s390x to qemu (PodUtils/podvm#718) |
| [T-006](podvm.md) | P1 | M | M2 | feature | done | Add a fully static Node.js with JSPI for linux-amd64 and linux-arm64 (PodUtils/podvm#718) |
| [T-007](podvm.md) | P1 | S | M2 | feature | done | Add a static erofs-utils (mkfs.erofs --tar=f) for linux-amd64 and linux-arm64 (PodUtils/podcrates#288) |
| [T-008](podvm.md) | P1 | S | M2 | feature | done | Test build of qemu-user with the persistent translation cache of podvm (PodUtils/podvm#727) |
| [T-009](podvm.md) | P1 | S | M2 | feature | done | Test build of qemu-system-x86_64 with the PCID of x86 for TCG (PodUtils/podvm#726) |
| [T-010](tools.md) | P1 | S | M2 | feature | done | Publish each binary as a bare asset BIN-ARCH-Linux-SET |
| [T-011](tools.md) | P1 | M | M2 | feature | done | A catalog of the tools: published, missing, source and links, checked for drift |
| [T-012](tools.md) | P2 | S | M2 | feature | done | Mirror an official static release of upstream |
| [T-013](tools.md) | P2 | M | M2 | feature | done | Share a build cache across packages |
| [T-014](tools.md) | P2 | L | M3 | feature | done | Build for the other architectures of the sibling projects with zig cc |
| [T-015](tools.md) | P1 | S | M2 | feature | done | Survey the sibling projects for the tools, the targets and the features they need |
| [T-016](tools.md) | P2 | L | M3 | feature | done | Add the tools of the list of the owner |
| [T-017](tools.md) | P2 | M | M3 | feature | done | Rebuild the published tools with all their features |
| [T-018](pipeline.md) | P3 | S | M3 | chore | done | Stop the releases of qemu and cloud-hypervisor when podos holds them (PodUtils/podos#5) |
| [T-019](pipeline.md) | P2 | S | M3 | defect | done | A release survives the API limit of github.token |
| [T-020](pipeline.md) | P2 | S | M3 | release | done | Re-release node, cargo-deny and incus with release-index.json, bare assets and the Sigstore bundle (GitHub #22, #24) |
| [T-021](pipeline.md) | P2 | M | M3 | feature | done | Verify each published release after the publish (GitHub #25) |
| [T-022](tools.md) | P2 | S | M3 | defect | done | Interpreter scripts in the archives fail in a scratch container (GitHub #21) |
| [T-023](tools.md) | P2 | S | M3 | defect | done | parallel of moreutils loses the output of done jobs (GitHub #23) |
| [T-024](tools.md) | P2 | S | M3 | defect | done | pasta of passt fails as root with EACCES before it joins the network namespace (GitHub #27) |
| [T-025](tools.md) | P2 | S | M3 | research | done | Align zig, cargo-zigbuild and cargo-deny with the pins of the siblings, and decide on cargo-nextest (GitHub #20) |
| [T-026](tools.md) | P3 | S | M3 | research | done | The post-quantum state of openssl, openssh, dropbear and curl (PodUtils/podcrates#294) |
| [T-027](tools.md) | P3 | M | M3 | measurement | done | Test the kernel features of the foreign hosts outside qemu-user (GitHub #26) |
| [T-028](tools.md) | P3 | M | M3 | feature | done | node with the Temporal API (Rust temporal_rs in V8) |
| [T-029](tools.md) | P2 | L | M3 | feature | done | A static Apptainer and each helper program that it runs |
| [T-030](tools.md) | P3 | M | M3 | feature | done | A static archivemount-ng for the archive images of Apptainer |
| [T-031](tools.md) | P3 | M | M3 | feature | done | The PRoot of rootless-containers for the builds of Apptainer as a user |
| [T-032](tools.md) | P2 | M | M3 | feature | done | A static rungvx of gvx with the patches of the TUN, inotify, netlink, console and link socket (GitHub #33) |
| [T-033](tools.md) | P2 | L | M3 | feature | done | A patched static Tailscale with DERP over WebSocket for each region, rebuilt on each release of upstream (GitHub #34) |
| [T-034](tools.md) | P3 | S | M3 | chore | partial | The relay between static-pkgs and the sibling projects of PodUtils (GitHub #35) |
| [T-035](pipeline.md) | P3 | S | M3 | feature | done | Check the SSH signature of a signed git tag |
| [T-036](pipeline.md) | P2 | S | M3 | feature | done | Run the Windows programs of tailscale-ws in the check |
| [T-037](pipeline.md) | P3 | S | M3 | defect | done | The notes of a release name no signer for a tarball with no signature |
| [T-038](pipeline.md) | P3 | M | M3 | feature | done | Check the SSH signatures of the other SSH-signed tags |
| [T-039](tools.md) | P3 | S | M3 | defect | done | The installer of tailscale-ws keeps stale stock files |
| [T-040](tools.md) | P2 | M | M3 | feature | done | A static ntfs-3g with ntfsprogs (GitHub #42) |
| [T-041](tools.md) | P2 | S | M3 | feature | done | A static uml-utilities: uml_mconsole, uml_moo and uml_mkcow (GitHub #42) |
| [T-042](tools.md) | P3 | M | M3 | feature | done | A static nbdfuse, nbdinfo and nbdcopy of libnbd (GitHub #42) |
| [T-043](tools.md) | P3 | M | M3 | feature | done | A static criu, if feasible (GitHub #42) |
| [T-044](tools.md) | P2 | L | M3 | feature | done | tailscale-ws P7 to P19: a UDP receive path that keeps up with a capped SO_RCVBUF (GitHub #43) |
| [T-045](tailscale.md) | P2 | S | M3 | feature | done | Report kernel UDP receive drops in status JSON |
| [T-046](tailscale.md) | P2 | M | M3 | feature | partial | Select a control transport for one approved destination (GitHub #55) |
| [T-047](tailscale.md) | P2 | M | M3 | feature | partial | Separate ephemeral enrollment from service state (GitHub #56) |
| [T-048](tailscale.md) | P2 | M | M3 | defect | partial | Reduce repeated SSH account lookups for an unknown UID (GitHub #57) |
| [T-049](tailscale.md) | P2 | L | M3 | feature | partial | Enroll and use a userspace node in one command (GitHub #58) |
| [T-050](tailscale.md) | P2 | M | M3 | feature | partial | Reduce writes for queued DERP traffic |
| [T-051](tailscale.md) | P2 | M | M3 | chore | done | Check upstream drift and replay patch changes |
