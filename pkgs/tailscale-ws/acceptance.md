# Acceptance record for tailscale-ws

## Transfer shutdown on v1.106.5

| Input | Git object |
| --- | --- |
| Tree of `patches/` | `1f0c413e51d73f06ba7d035e5e85ae3c2b69312f` |
| Source tree after replay | `870de4610ec9d18b55e30bcba77879f948d614e3` |

Only the P28 transfer test changed in the applied source. The first
[s390x build job](https://github.com/PodUtils/static-pkgs/actions/runs/48966853619/job/150608529593)
failed in this test on the amd64 build host. The log identifies the
child exit check. It does not identify the cause.

To reproduce the local race, use the test coordinator's
`HoldMapRequest` hook to delay each writable non-streaming map request
by 500 ms. Run concurrent copies of `TestRelayPatchP28Transfer`.
Before the change, two of 72 child runs reached the 40 s deadline
after the receipt and remote exit. In a separate run, the sender
finished but the receiver remained in `sc.Wait` until that deadline.

The receiver now waits for the sender function to return. It does not
depend on TCP shutdown across a route that logout can remove. The
parent still checks the digest, diagnostic and exit code 37. The child
still checks both logouts and removal of both nodes. All 72 delayed
parent tests passed. All 24 runs with three concurrent workers in a
one-CPU container without external networking passed. The restricted
checks also passed with Unix sockets denied, route netlink denied,
and both denied.

## P33 and P34 on v1.106.5

| Input | Git object |
| --- | --- |
| Tree of `patches/` | `b1f854ec5c4e8383119d7a3b745df70cd58d49e3` |
| Source tree after replay | `eccfb04b6b712b53d4d48ba8be1c7ffbc32fab02` |

* The isolated TLS fixture opened eight connections per group. Each
  group shared one mint request. The second group used the renewal
  window. Redirect, denial, cancellation and rate limit checks passed.
* A test in a fresh Linux amd64 container used the approved forwarder.
  Two control key requests returned HTTP 200 with distinct admissions.
  The test advanced the local renewal deadline between connections.
  It did not wait for a 72-hour token to expire.
* A second container ran the Tailbridge supervisor with a staged
  daemon and no podnet process. The daemon received a browser
  challenge. This check stopped before browser sign-in. It used no
  admission file or token helper. The root was read-only. The UID
  had no account. No peer test ran.

## P31 and P32 on v1.106.5

| Input | Git object |
| --- | --- |
| Tailscale v1.106.5 | `9427c4b5d01e9f0374794cfa58dd3afd987f617a` |
| Tree of `patches/` | `b59fa4ecca428c4f458bbe3a73835e51f582984c` |
| Trial source and replay | `ed8e8c25396f28ecf45b23895aa3abeb7404865f` |

* A Linux amd64 [trial](userspace.md#trial-and-timing) on the approved
  control relay required browser sign-in and administrator approval.
  It reported a fresh map after 87.608 s and logout after 87.956 s.
  These times include the operator actions. See the
  [trial record](../../TODO/tailscale.md) for the earlier failures.
  The client requested ephemeral mode. The server omitted that field.
  The operator saw the entry disappear after logout. The trial did
  not check peer traffic or mailbox delivery.
* The local coordinator tests checked approval, cancellation and
  timeout under all three socket restrictions. No command ran before
  approval. The coordinator removed the pending device on shutdown.
* The local control test checked the exact HTTP 410 response, one
  same-node check and a pending map. The live trial did not record
  the HTTP result of the browser follow-up.

## P27 to P30 on v1.106.5

The [patch tool](../../docs/maintenance.md) and a separate application
gave the same source tree for P1 to P30.

| Input | Git object |
| --- | --- |
| Tailscale v1.106.5 | `9427c4b5d01e9f0374794cfa58dd3afd987f617a` |
| Tree of `patches/` | `f7cd888cfb4be70731ddaec84b4e5b7b64676343` |
| Source tree after application | `409c06fa41e03635478c52834309d380fd2488c4` |

* In the local 40-second interruption test, the client reported a fresh
  map 354 ms after the test coordinator released the next stream.
  It kept the same node. It ran the application once. This measures
  [map recovery](userspace.md#regression-test) only.
* The [two-node test](peer-ssh.md) passed on Linux amd64 with Unix
  sockets denied, route netlink denied and both denied. The container
  had no external network. The client sent 1,100,000 bytes. It
  verified the SHA-256 receipt and returned 37. Both nodes logged out.
* Each container also ran two [trials](userspace.md#trial-and-timing).
  Each trial required new approval and left no node on the local
  coordinator. A separate proxy test returned HTTP 403 once for a
  regular session and once for a trial. Neither process produced
  approval output or left a session directory.
* See [DERP tests](derp-performance.md#derp-server-round-trips-p29)
  for the TLS WebSocket measurements. Live route checks remain open.

## Earlier candidate with P20 to P26

These checks cover the candidate of 2026-12-12. The previous
[release job](https://github.com/PodUtils/static-pkgs/actions/runs/48903596415)
built P1 to P19. It gives no release evidence for this candidate.

| Input | Git object |
| --- | --- |
| Recipe before the change | `27bdf8f6de6cda2dd53b834c8cf3850d96882495` |
| Tailscale v1.106.5 | `9427c4b5d01e9f0374794cfa58dd3afd987f617a` |
| Tree of `patches/` | `0246805898f535d4f40c019a8633ea10bb75c798` |
| Source tree after application | `84f5a5d4033d5358b1e97250078a71a80524a2ad` |

### Build and test jobs

The [dry run for 1.106.5.1](https://github.com/PodUtils/static-pkgs/actions/runs/48934527736)
used [commit aecfb86](https://github.com/PodUtils/static-pkgs/commit/aecfb868a9b53cbef862795568e69a751156e882).
All ten package jobs passed. The
[assembly job](https://github.com/PodUtils/static-pkgs/actions/runs/48934527736/job/150507495172)
checked the release index and SHA256SUMS. The
[image comparison](https://github.com/PodUtils/static-pkgs/actions/runs/48934527736/job/150507754569)
passed. The dry run skipped the tag, publication and registry push.

* Linux amd64, arm64, i686, armv6, armv7, riscv64, loongarch64,
  ppc64le and s390x passed the package checks. The foreign host
  checks use emulation.
* The separate restricted tests passed on native
  [amd64](https://github.com/PodUtils/static-pkgs/actions/runs/48934430427/job/150504204180)
  and [arm64](https://github.com/PodUtils/static-pkgs/actions/runs/48934430427/job/150504203964).
  Both runners reported a zero UDP drop count in both interfaces.
* The [Windows amd64 job](https://github.com/PodUtils/static-pkgs/actions/runs/48934527736/job/150504581390)
  checked both programs and ran eight installer cases under Wine 11.
  A real Windows host is still necessary for acceptance.

The [unsigned test archive](https://github.com/PodUtils/static-pkgs/actions/runs/48934527736/artifacts/16599099408)
expires on 2026-12-26. GitHub reports the SHA-256 digest
`975c959467ab3712e7896c84242bfad3ad41bcb6b8d39eac2bd6a3bc8da50e72`
for the artifact ZIP. Use the SHA256SUMS file in the archive to check
the individual assets. Wait for a verified signature before deployment.

### Local checks

* The [patch tool](../../docs/maintenance.md) and a separate application
  with `git apply --whitespace=error` gave the same tree. The stable tag
  check matched the current pin. The offline update suite passed.
* Linux amd64, Go 1.27.4, cgo off and `ts_debug_websockets`. The
  [patch suite](README.md#patches) ran in 24 packages. All 26 patch
  numbers had a passing test. The 41 passing tests include the local
  browser, registration, map, logout and restart fixtures. See
  [control](control.md) for the separate proxy and WSS fixtures.
* The native amd64 package passed static, version and scratch checks.
  Both status and metrics gave zero UDP drops. The capability probe
  passed. The shipped daemon stopped after one HTTP 403 response
  from a loopback proxy in a container with no external network.
  The test detected no extra TCP listener at the proxy request and
  no approval output.
* The UID-specific login test skips on an ordinary account. It passed
  separately on Alpine with a read-only root, no capabilities and UID
  and GID 12345 absent from the account database. Both a command and
  a PTY worked. See [SSH](ssh.md) for the group requirement.
* The browser fixture passed in that container with Unix sockets
  denied, with route netlink denied and with both denied. Each run
  used a local test coordinator with no external network.
* Two local tsnet nodes exchanged 196611 binary bytes. The client
  rejected self, loopback and an address outside the peer map.
  A separate SSH fixture checked binary streams, exit code 37 and a
  changed host key. Neither test proves a live mailbox exchange.
* The Linux arm64 cross-build used the recipe version stamps. The
  static checks passed for all three programs. QEMU 11.1.3 ran the
  version and capability probes and rejected a missing profile. The
  daemon reported `NeedsLogin` with `--ephemeral`. The CLI reported a
  request with no server confirmation. The emulator did not provide
  `SO_RXQ_OVFL`. The counter was absent from status and metrics.
* The upstream regression tests for node equality, map updates, peer
  changes and the DERP rate limit passed. The Windows amd64 build
  produced the daemon, the CLI and 23 test binaries. The PE checks on
  the programs found only `kernel32.dll` in the import table. The local
  check did not run a Windows program. The CI results are above.
* See the [DERP measurements](derp-performance.md) for the local
  comparison. No public route result is available.

### Local build digests

The table gives SHA-256 digests of a local Linux amd64 package and
cross-builds for local tests. The cross-builds use local paths. No
release signature covers these files. Do not use them as release pins.

| Program | SHA-256 |
| --- | --- |
| Linux amd64 1.106.5.1 archive | `f0e2a64d479d4604ba135fc5e77852690acddc741b0a281804e700562fabc180` |
| arm64 tailscale | `3a820abfb70331b97f2cd7c511c02a338508997e129720e9541e206f7360e3d1` |
| arm64 tailscaled | `e63791226c7cc4c51b553ad822c5f5f993d3e9d0df260cd6284511cfc1ca9ae9` |
| arm64 derper | `391ce7b4d68cb263bdd47b5b601979793af5a9fbbafe07d7f8bb8e6ece73acd7` |
| Windows amd64 tailscale.exe | `f7dc531d2c6d58de5df3c55a4b2b1e9b9b304deb3bdaa4c817c65272a5f3f55c` |
| Windows amd64 tailscaled.exe | `c30ed0e6aea56626fa17f63ccbfa0a9738f479ac0206c9bed90d26bfbea4ef66` |

## Live test limit

The [Tailbridge script](https://github.com/PodUtils/pods/blob/a4340c7b0b3a89772ac7fd7bd8cad3bf5ab95bb7/scripts/tailbridge)
installed its own pin, `tailscale-ws-1.106.4.4`, in a disposable
container with SSH off. The provider returned HTTP 403 for the control
upgrade. The daemon stayed in `NeedsLogin`. It received no browser URL.
The test stopped and the container was removed. The route needs operator
approval before another attempt. No alternate route was tried.

## Release and recovery checks still required

1. Record the final release digests and signing result. Run the
   Windows installer on Windows.
   Keep the last verified release in a separate directory. Verify the
   signature and digests of a replacement before its first run.
2. Test the replacement by its absolute path. Check the version, patch
   tree and [capabilities](userspace.md). Use a private trial directory.
   Keep the service, durable SSH files and previous binary unchanged.
   Stop the trial if it fails. Restore the previous service path if
   necessary. A new ephemeral process needs fresh browser approval.
3. Follow [#58](https://github.com/PodUtils/static-pkgs/issues/58)
   on each approved host, including the original host. Record direct
   and relay profiles separately. Stop at a denial. Require a server
   report for ephemeral proof, a fresh map and a pinned peer transfer.
   Check one harmless mailbox request and its reply. Verify removal on
   the server. Do not record approval URLs, node IDs or admission data.
4. Compare stock, the previous release and the candidate on each
   approved route. Measure time to approval URL and time from approval
   to first application byte. Report median and p95. Measure recovery
   after a 40-second interruption. Check for a response within 10
   seconds of restoration. Never replay an unconfirmed write. Record
   payload in both directions with one and four streams, CPU, peak
   RSS, drops and reconnects. Activate only a verified replacement.
