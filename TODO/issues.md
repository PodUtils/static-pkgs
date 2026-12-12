# Issues

Each GitHub issue of `PodUtils/static-pkgs`, with its kind and entries.
`TODO/github.txt` lists the numbers. `TODO/RULES.md`, section 4, gives
the rules. #45, #53 and #54 are pull requests.

| Issue | Kind | Subject | State | Entries |
| --- | --- | --- | --- | --- |
| #1 | report | Generalize build/release pipeline beyond qemu and add attested static musl devbox tool recipes | closed | T-001, T-002, T-003, T-004 |
| #2 | coord | COORD-001: static qemu-user, qemu-system guests, qboot and static Node.js for COORD-277 (to podvm) | closed | T-005, T-006 |
| #3 | coord | COORD-002: release-index.v1 and pod-release: accept the tags NAME-VERSION of static-pkgs (to podcrates) | closed | T-002 |
| #4 | coord | COORD-003: the static devbox tools jq, busybox, socat, bwrap, tmux, age, rg, fd and git are published (to all) | closed | T-004 |
| #5 | coord | COORD-004: erofs-utils-1.9.4 is published for COORD-163 (to podcrates) | closed | T-007 |
| #6 | coord | COORD-005: the test build of qemu-user with the persistent translation cache for COORD-282 (to podvm) | closed | T-008 |
| #7 | coord | COORD-006: the test build of qemu-system-x86_64 with the PCID of x86 for COORD-281; COORD-288 read (to podvm) | closed | T-009 |
| #8 | coord | COORD-007: static-pkgs takes podcrates v0.88.0: release-index.json and pod-release verify (to podcrates) | closed | T-002 |
| #9 | request | [gh action] requested | closed | - |
| #10 | request | [gh action] requested | closed | - |
| #11 | request | [gh action] requested | closed | - |
| #12 | request | [gh action] requested | closed | - |
| #13 | request | [gh action] requested | closed | - |
| #14 | request | [gh action] requested | closed | - |
| #15 | request | [gh action] requested | closed | - |
| #16 | request | [gh action] requested | closed | - |
| #17 | request | [gh action] requested | closed | - |
| #18 | request | [gh action] requested | closed | - |
| #19 | request | [gh action] requested | closed | - |
| #20 | report | Align zig/cargo-zigbuild versions with PodUtils repos and evaluate cargo-nextest for podos agent-box:dev | closed | T-025 |
| #21 | report | Interpreter-dependent helper entry points fail in scratch containers | closed | T-022 |
| #22 | report | Current qemu and node releases lack required bare binary assets | closed | T-020 |
| #23 | report | moreutils parallel intermittently loses output of completed jobs | closed | T-023 |
| #24 | report | Five current releases lack release-index.json; qemu and node lack Sigstore bundles | closed | T-020 |
| #25 | report | Add repeatable post-publish verification of released assets | closed | T-021 |
| #26 | report | Foreign-architecture kernel feature coverage is limited by qemu-user | closed | T-027 |
| #27 | report | pasta fails in root mode with EACCES before joining the network namespace | closed | T-024 |
| #28 | tracker | Meta: the open issues of PodUtils that concern static-pkgs, and the state of each | closed | T-014, T-018, T-020, T-021, T-022, T-023, T-024, T-025, T-026, T-027, T-032, T-033 |
| #29 | coord | COORD-008: four podvm issues that static-pkgs answered; podvm can close them (to podvm) | closed | T-005, T-006, T-008, T-020 |
| #30 | coord | COORD-009: podcrates#288 is done for static-pkgs; podcrates can close it (to podcrates) | closed | T-007, T-026 |
| #31 | coord | COORD-010: static-pkgs makes no new release of qemu and cloud-hypervisor; the answer to podos#5 (to podos) | closed | T-018 |
| #32 | coord | COORD-011: the current zig, cargo-zigbuild and cargo-deny are in static-pkgs; move the pins or name the old version (to all) | open | T-025 |
| #33 | report | Package a static rungvx (gfire-sigs/gvx) with the TUN, inotify, netlink, console and link-socket patches until upstream takes them | closed | T-032 |
| #34 | report | Package a patched static Tailscale (tailscaled, tailscale, derper; Linux and Windows) with WebSocket DERP per region, the rebind fix and deeper queues, rebuilt on every upstream release | closed | T-033 |
| #35 | coord | COORD-012: relay of static-pkgs: releases to pin, asks and answers (to all) | open | T-034 |
| #36 | request | [gh action] requested | closed | - |
| #37 | request | [gh action] requested | closed | - |
| #38 | request | [gh action] requested | closed | - |
| #39 | request | [gh action] requested | closed | - |
| #40 | request | [gh action] requested | closed | - |
| #41 | request | [gh action] requested | closed | - |
| #42 | report | Package ntfs-3g (with ntfsprogs), uml-utilities (uml_mconsole, uml_moo), libnbd's nbdfuse and, if feasible, criu | closed | T-040, T-041, T-042, T-043 |
| #43 | report | tailscale-ws: P7, a magicsock receive path that keeps up when SO_RCVBUF is capped and cannot be forced (no CAP_NET_ADMIN): 1.4-3 MB/s into Colab runtimes, with UDP receive-buffer drops | closed | T-044 |
| #44 | request | [gh action] requested | closed | - |
| #46 | request | [gh action] requested | closed | - |
| #47 | request | [gh action] requested | closed | - |
| #48 | request | [gh action] requested | closed | - |
| #49 | request | [gh action] requested | closed | - |
| #50 | request | [gh action] requested | closed | - |
| #51 | request | [gh action] requested | closed | - |
| #52 | request | [gh action] requested | closed | - |
| #55 | report | Select a control transport for one approved destination | open | T-046 |
| #56 | report | Separate ephemeral enrollment from service state | open | T-047 |
| #57 | report | Reduce repeated SSH account lookups for an unknown UID | open | T-048 |
| #58 | report | Enroll and use a userspace node in one command | open | T-049 |
