This file covers the patched Tailscale package and its release checks. Run Go tests in the patched upstream tree.
See the [acceptance record](../pkgs/tailscale-ws/acceptance.md) for
the source tree, local tests and live test limit.

## Signed release 1.106.5.6

The [build](https://github.com/PodUtils/static-pkgs/actions/runs/49006217246)
used [289ef11](https://github.com/PodUtils/static-pkgs/commit/289ef119e27b895424a100887dd51a5203385392).
The [tag workflow](https://github.com/PodUtils/static-pkgs/actions/runs/49007462606)
signed the checksums for [tailscale-ws-1.106.5.6](https://github.com/PodUtils/static-pkgs/releases/tag/tailscale-ws-1.106.5.6).
The patch tree is the same as in the last dry run.

Run `sh scripts/verify-release.sh --run-checks --check-hosts amd64 tailscale-ws-1.106.5.6`.
On 2026-12-12 the check found no faults in the 104 published files.
It verified the signature, checksums, asset digests and release index.
Static and bare asset checks passed for all ten targets. The local
runtime check covered Linux amd64. The build used Wine for Windows
and emulation for foreign Linux targets.

In a read-only Linux amd64 container without network access, the
published daemon reported `1.106.5-t9427c4b5d-g1f0c413e5` and both
`relay-mint-v1` and `daemon-relay-mint-v1`. See the
[control route options](../pkgs/tailscale-ws/control.md).
The package version is 1.106.5.6. The upstream version is 1.106.5.

## P1 to P34 test build on 2026-12-12

[Recipe b55f5c4](https://github.com/PodUtils/static-pkgs/commit/b55f5c482b926a34145f7a2c24340a9969e588e2)
adds native relay admission to both Linux entry points.
The [native checks](https://github.com/PodUtils/static-pkgs/actions/runs/48966844225)
passed on amd64 and arm64. The [Tailbridge integration](https://github.com/PodUtils/pods/pull/8)
requires a daemon with `daemon-relay-mint-v1`. Earlier signed releases
use the existing transport.

The first [1.106.5.5 dry run](https://github.com/PodUtils/static-pkgs/actions/runs/48966853619)
failed in the P28 transfer test on the amd64 builder for s390x.
The [local reproduction and correction](../pkgs/tailscale-ws/acceptance.md#transfer-shutdown-on-v11065)
cover an intermittent wait for connection shutdown after the sender
finished. The test now checks completion before closing the receiver.
No production code changed in this correction.
The [retry of the original job](https://github.com/PodUtils/static-pkgs/actions/runs/48966853619/job/150686918260)
passed on the original source.

The Go race detector passed 20 runs of the P23 and P33 tests. A
separate local TLS test used a 20 s lifetime and the system clock.
It ran four groups of eight concurrent connections. The delays
between groups were 8 s, 9 s and 22 s. The relay counted one, one,
two and three total mint requests after the groups. It received no
mint request between groups. This tested reuse, early renewal and
renewal after expiry in a container without external networking.

The P30 trial used the version flags of the package. A local
coordinator checked the version and package on each registration.
The three runs with two sessions each gave
`1.106.5-t9427c4b5d-g1f0c413e5` and `tsnet`. These checks used
temporary Go test overlays. They did not change the package.

The [1.106.5.6 dry run](https://github.com/PodUtils/static-pkgs/actions/runs/48992535012)
used [93bcf4e](https://github.com/PodUtils/static-pkgs/commit/93bcf4e61e7f3dc0861bfdd6504c884f124e4aed).
All nine Linux builds and Windows amd64 passed. The foreign Linux
checks used emulation. The Windows checks used Wine. The separate
[native Linux checks](https://github.com/PodUtils/static-pkgs/actions/runs/48992535241)
passed on amd64 and arm64.

The [assembly job](https://github.com/PodUtils/static-pkgs/actions/runs/48992535012/job/150696076840)
checked the index and the asset digests. GitHub reports SHA-256
`392093db99b6d91fdff55faa195576f180de6e290a6d2f302c8111bc41975292`
for the [unsigned test archive](https://github.com/PodUtils/static-pkgs/actions/runs/48992535012/artifacts/16625680929).
It expires on 2026-12-26. Use it for tests only.

## P1 to P32 test build on 2026-12-12

[Recipe cd2da42](https://github.com/PodUtils/static-pkgs/commit/cd2da42e93df5310ac3c57a44633cf71bc9a9b31)
has the same source tree as the fourth relay trial. The local trial
used a test binary with no version stamps. It reported
`1.106.5-ERR-BuildInfo` to the control service. A second build used
the version stamps of the recipe. The local test coordinator received
`1.106.5-t9427c4b5d-gb59fa4ecc` and package `tsnet` at registration.
This second test used no live account. Check the
[version before a trial](../docs/maintenance.md#check-the-client-version-before-a-live-trial).

The local patch suite passed in 25 Go packages. The login test
for an unknown UID skipped on the host. It passed in a read-only
container as UID 12345. The browser, transfer, trial and device
approval tests passed under each of the three socket restrictions.

The [1.106.5.4 dry run](https://github.com/PodUtils/static-pkgs/actions/runs/48964210269)
passed all nine Linux builds and [Windows amd64](https://github.com/PodUtils/static-pkgs/actions/runs/48964210269/job/150600207375).
The foreign Linux checks used emulation. The Windows checks used
Wine. A test on Windows hardware remains open. Both native Linux jobs
([amd64](https://github.com/PodUtils/static-pkgs/actions/runs/48964209950/job/150600163473)
and [arm64](https://github.com/PodUtils/static-pkgs/actions/runs/48964209950/job/150600163727))
passed the status checks and the restricted container tests.

The [assembly job](https://github.com/PodUtils/static-pkgs/actions/runs/48964210269/job/150603217673)
checked the release index and SHA256SUMS. GitHub reports SHA-256
`333028737c47fb929b16aa5e6be5f8c845ef81bf5a59438f195f82e95f126bf1`
for the [unsigned test archive](https://github.com/PodUtils/static-pkgs/actions/runs/48964210269/artifacts/16613390226).
The archive expires on 2026-12-26. The dry run skipped
the tag, release and registry push.

## P1 to P30 test build on 2026-12-12

The [1.106.5.3 dry run](https://github.com/PodUtils/static-pkgs/actions/runs/48940938687)
used [55e28be](https://github.com/PodUtils/static-pkgs/commit/55e28be1a499a6537406e6f2f78b5f34fb4d8cd2).
All nine Linux targets and Windows amd64 passed. The foreign Linux
checks use emulation. The [Windows job](https://github.com/PodUtils/static-pkgs/actions/runs/48940938687/job/150525609674)
ran eight installer cases under Wine 11. A Windows host test remains open.

The [assembly job](https://github.com/PodUtils/static-pkgs/actions/runs/48940938687/job/150527675876)
checked the index and asset digests. The [image job](https://github.com/PodUtils/static-pkgs/actions/runs/48940938687/job/150527905849)
downloaded the [unsigned archive](https://github.com/PodUtils/static-pkgs/actions/runs/48940938687/artifacts/16602981841)
and reported the same SHA-256 as the upload and the GitHub record,
`5242a5014574d535dcf486a6108622abd1acbd9356105901ce6a8a46f3784060`.
The archive expires on 2026-12-26. Use it for tests only. The dry run
skipped the tag, release and registry push.

The native [amd64](https://github.com/PodUtils/static-pkgs/actions/runs/48940938965/job/150525486002)
and [arm64](https://github.com/PodUtils/static-pkgs/actions/runs/48940938965/job/150525486028)
jobs passed. Both checked the command and PTY for an unknown UID.
Both ran browser login, transfer and trial tests under each socket
restriction. Each proxy denial stopped the session after one attempt.
Status and debug metrics both reported zero UDP receive drops.

The earlier [s390x package](https://github.com/PodUtils/static-pkgs/actions/runs/48940073741/job/150522670123)
and [native arm64 job](https://github.com/PodUtils/static-pkgs/actions/runs/48940071608/job/150522621356)
failed during Go tests. The old log tail omitted the test names.
The cause is unknown. The next run used the same patch tree and test
requirements with the full log reporter in T-051.

# T-045: Report kernel UDP receive drops in status JSON

**Source:** Pull request #54
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** S
**Status:** done

## Problem

Scripts cannot tell a known zero from a host with no kernel drop metric.

## Premise

P9 reads the process counter. The PR tests the same value through the CLI.

## Approach

Read the P9 snapshot. Check the builder, exact JSON integers and idle daemon metrics.

## Prove

`go test -tags ts_debug_websockets -run TestRelayPatchP20 ./wgengine/magicsock`

## Done

2026-12-12. P20 passed its JSON tests. The native amd64 daemon and
CLI reported the same zero in both interfaces. The arm64 emulator had
no socket counter. Both interfaces omitted the value.

# T-046: Select a control transport for one approved destination (GitHub #55)

**Source:** GitHub #55
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** partial

## Problem

An HTTPS proxy can permit key retrieval and reject the control upgrade. A DERP connection cannot perform login.

## Premise

The report used a separate supervisor and six proxy settings. The TCP forward and DERP endpoints have different protocols.

## Approach

Keep the provider proxy and trust roots. Scope the approved relay to the control origin. Bound attempts and stop at a denial. Test Noise through a local proxy.

## Prove

`go test -tags ts_debug_websockets -run "TestRelayPatchP(23|32|33|34)" ./control/controlclient ./net/controlrelay ./cmd/tailscaled`

**Standard route trial on 2026-12-12**

From 09:54:40 to 09:54:51 UTC, a fresh unprivileged Linux container
ran the P30 source with a temporary diagnostic overlay. The overlay
reported the response stage, status and TLS verification. The test
kept the provider proxy and CA bundle. It used the standard profile
and trial mode. It requested no peer command.

The client verified TLS on both responses. The control key request
returned HTTP 200. The POST to `/ts2021` requested the
`tailscale-control-protocol` upgrade. It received HTTP 403 instead
of HTTP 101. The failure occurred before browser approval. The result
does not identify which service issued the denial or the policy rule.
No login URL arrived. The process stopped and the container was removed.
No second route was tried. Check the control origin and proxy records
for this interval before another attempt on that route.

**Native relay admission**

P33 and P34 add same-origin minting and renewal. The daemon and the
browser command require an explicit approved relay. See the
[replay and live checks](../pkgs/tailscale-ws/acceptance.md#p33-and-p34-on-v11065).
The supervisor needs a release with `daemon-relay-mint-v1` to select
native admission. The signed package with P1 to P19 lacks this option.

**Approved relay trials on 2026-12-12**

The operator selected an authenticated WebSocket forward route for
control on port 443. All four trials ran as an unprivileged user in
fresh containers with a read-only root and a private memory store.
They retained the provider proxy and CA trust. SSH stayed off.

* P30 received a browser challenge after 12.439 s. The operator
  approved it and reported an offline or expired device. Registration
  returned HTTP 410. The client did not report a fresh map.
* A diagnostic build of P30 got HTTP 200 for the initial registration.
  Both registration requests set the ephemeral flag. The follow-up
  got HTTP 410 after 19.629 s. The client timeout was ten minutes.
* A local candidate matched the response `auth path not found`. It
  checked the same pending identity once with the same coordinator.
  It kept the ephemeral flag and omitted the spent URL. The coordinator
  returned HTTP 200. The response did not meet all the checks for a
  confirmed registration. The test did not distinguish which check
  failed. The operator saw a request for administrator approval
  in the browser. This confirms a second approval step. It does
  not identify the cause of HTTP 410.
* P31 and P32 received the challenge at 12.604 s. The operator
  completed both approvals. The client reported `admin-approval=pending`,
  confirmed registration and received a fresh map at 87.608 s.
  It reported `logout=acknowledged` at 87.956 s. These times include
  both human approvals. This trial did not record HTTP status codes.
  Only the local fixture proves the P32 recovery branch.

All four containers and their private stores are gone. The server
omitted the ephemeral report on the successful trial. The operator
refreshed the Machines page and reported that the newest entry had
disappeared. This observation does not prove the type of enrollment.
Keep the first route's HTTP 403 separate from the
later registration results. Do not log URLs, device identifiers or
admission data.

# T-047: Separate ephemeral enrollment from service state (GitHub #56)

**Source:** GitHub #56
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** partial

## Problem

A service needs explicit ephemeral browser login, durable settings and truthful restart and removal status.

## Premise

The server can omit the ephemeral bit. A memory store needs fresh approval after a restart.

## Approach

Separate requested and reported state. Refuse file-backed identity in explicit ephemeral mode. Check approval, logout, abrupt stop and restart.

## Prove

`go test -tags ts_debug_websockets -run TestRelayPatchP22 ./cmd/tailscaled ./tstest/integration`

# T-048: Reduce repeated SSH account lookups for an unknown UID (GitHub #57)

**Source:** GitHub #57
**Category:** defect
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** partial

## Problem

A successful SSH session can print four getent failures for one account that has no passwd entry.

## Premise

The report used a read-only root and UID 12345. The existing fallback can run a command.

## Approach

Preserve account and policy checks. Separate absent records from resolver errors. Test commands and PTY use.

## Prove

`go test -tags ts_debug_websockets -run TestRelayPatchP21 ./util/osuser ./ssh/tailssh`

# T-049: Enroll and use a userspace node in one command (GitHub #58)

**Source:** GitHub #58
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** L
**Status:** partial

## Problem

A host can deny both Unix sockets and route netlink. The client needs private browser approval without a reusable key, an approved control route, fresh map and independent service proof.

## Premise

The report covers a test coordinator on loopback. That does not prove a live map or a mailbox reply.

## Approach

Use an in-process client. Lock the profile, protect the approval channel and bound startup. Check one pinned SSH command without replay. Test denial and cleanup. Record live service, recovery, release and rollback evidence separately.

## Prove

`go test -tags ts_debug_websockets -run "TestRelayPatchP(24|26|27|28|30|31)" ./cmd/tailscaled ./tsnet ./health`

Check the replacement map after an interruption. Run the pinned command
between two local nodes. Check a receipt and exit status. A trial must
log out without a peer command. Keep public service checks separate.

The live trial in T-046 confirms a fresh map on a Linux amd64
container. It did not test the original host, a peer, or a mailbox.

On 2026-12-12 a local experiment extended P28 with a temporary Go
test overlay. After the receiver read the input, its test coordinator
closed both control connections. It dropped new control connections
for 40 seconds. The peer connection stayed up. The receiver waited
for both clients to report fresh maps before it sent the digest.
All five runs kept both node identities. Each client reported one
approval. Each transfer gave the correct digest and exit status 37.
From restoration to receipt and sender logout, the median was 4.92 s
and the range was 1.02 to 6.04 s. Four of the runs shared one host
at the same time. This experiment does not cover a peer path outage.
The regular P27 and P28 tests check the two operations separately.

# T-050: Reduce writes for queued DERP traffic

**Source:** Owner request
**Category:** feature
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** partial

## Problem

Each per-packet write increases work under load. A large WebSocket message can disconnect an older peer.

## Premise

The relay uses bounded batches of complete frames. Live path rates vary by route.

## Approach

Batch only queued sends. Bound work and preserve order. Test light and heavy traffic. Compare the same routes before and after the change.

## Prove

`go test -tags ts_debug_websockets -run "TestRelayPatchP(25|29)" ./derp ./derp/derphttp ./derp/derpserver ./wgengine/magicsock`

P29 adds a local server comparison with one and four client pairs.
See `pkgs/tailscale-ws/derp-performance.md` for the measured ranges.
The approved public route comparison remains open.

# T-051: Check upstream drift and replay patch changes

**Source:** Owner request
**Category:** chore
**Milestone:** M3
**Priority:** P2
**Effort:** M
**Status:** done

## Problem

A clean patch application alone cannot verify the upstream pin or the tree that a replacement patch produces.

## Premise

The scheduled job reads a stable tag and tests patches before publication.

## Approach

Check source identity, queue coverage and stable tag drift. Reproduce a replacement from the pinned commit and verify its tree.

## Prove

`python3 -I scripts/bump_tailscale_ws_test.py`

## Done

2026-12-12. The offline tests passed. The live check matched v1.106.5
and its commit. The preparation tool replayed the queue from that commit.
See `docs/maintenance.md` for the checks on each update.

The build reads the full test log on failure. Check the name of the
failed test, the last test source location and the package. Keep raw
diagnostics private. A test of the reporter on Linux and in the build
image found an error before the last 80 lines and omitted private text.
