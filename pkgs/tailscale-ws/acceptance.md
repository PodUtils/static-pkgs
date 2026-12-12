# Acceptance record for P20 to P26

These checks cover the candidate of 2026-12-12. The previous
[release job](https://github.com/PodUtils/static-pkgs/actions/runs/48903596415)
built P1 to P19. It gives no release evidence for this candidate.

| Input | Git object |
| --- | --- |
| Recipe before the change | `27bdf8f6de6cda2dd53b834c8cf3850d96882495` |
| Tailscale v1.106.5 | `9427c4b5d01e9f0374794cfa58dd3afd987f617a` |
| Tree of `patches/` | `0246805898f535d4f40c019a8633ea10bb75c798` |
| Source tree after application | `84f5a5d4033d5358b1e97250078a71a80524a2ad` |

## Local checks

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
  the programs found only `kernel32.dll` in the import table. No test
  ran on Windows. Go resolved the dependencies of all seven other
  Linux targets. These targets still need a build and a runtime check.
* See the [DERP measurements](derp-performance.md) for the local
  comparison. No public route result is available.

## Local build digests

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

1. Record the candidate CI jobs, target digests and signing result.
   Check each host of `pkg.toml` and run the Windows installer on Windows.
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
