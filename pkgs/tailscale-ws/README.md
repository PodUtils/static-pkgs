# tailscale-ws

`tailscaled`, `tailscale` and `derper` of Tailscale at the version of
`pkg.toml` (`version`), built from the release tag `vVERSION` of upstream
with the patch queue of `patches/` (P1 to P34), fully static (the Go of
the `[[dep]]` go of `pkg.toml`, `CGO_ENABLED=0`),
for a Linux host (each of `hosts` in `pkg.toml`), and `tailscaled.exe`
and `tailscale.exe` for Windows amd64 with an overlay installer. The patches add DERP
over WebSocket for each region, keep a WebSocket DERP connection across
a rebind, and make the DERP write queue deeper (T-033, GitHub #34).
P7 to P13 change the receive path of a UDP socket with a capped
receive buffer and of netstack TCP (T-044, GitHub #43). P14 and P15
keep inbound traffic on a private WebSocket DERP region when the direct
UDP path is shaped (T-044, PodUtils/static-pkgs#45). P16 to P19 put
the datagrams of the spread of P11 back in WireGuard counter order
before wireguard-go (T-044). P20 adds a receive drop counter to status JSON.
The stock mirror in `pkgs/tailscale` stays separate.

## Choose a mode

* Keep the usual daemon and CLI for a persistent device. See
  [SSH for a UID without a passwd entry](ssh.md) for the Linux fallback.
* For a temporary identity with a service directory, see
  [ephemeral enrollment](ephemeral.md). A restart needs new approval.
* For one Linux session without a TUN or a local socket, use
  [userspace login](userspace.md). Select [one approved control
  route](control.md). To run an application, add the [pinned SSH
  options](peer-ssh.md). Check `tailscaled userspace --capabilities`
  before selecting this mode. Use [a trial](userspace.md#trial-and-timing)
  to check a replacement before activation. Older releases lack the command.
* See [DERP write measurements](derp-performance.md) for the batch
  limits and the test method. A single packet uses the original send.
* See the [acceptance record](acceptance.md) for test results and open checks.

The binaries hold no deployment configuration: no DERP region, no host
name and no tailnet name. With no knob set, they behave as upstream plus
P3 (the rebind fix), P4 (a write queue of 256), P6 (no WebSocket read
limit), P7 and P8 (a receive ring of 32 MiB on Linux), P9 and P13 (log
lines), and P10 (a larger netstack TCP receive buffer). P20 exposes the drop
counter where available. P21 handles a missing SSH account on Linux.
P25 groups queued DERP writes without an extra wait. The spread of
P11 and P12 is off, and with it the reorder stage of P16 to P19. The
fallback of P14 and P15 is off. On Windows and on each GOOS other than
Linux, P7 to P12 and P16 to P19 change nothing; only the log line of P13
stays. P14 and P15 are the same on each GOOS.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`VERSION`, or `VERSION.N` for a rebuild or a change of the queue):

| Asset | Member or contents |
| --- | --- |
| `tailscale-ws-RELEASE-linux-ARCH.tar.gz` | `./bin/tailscaled`, `./bin/tailscale`, `./bin/derper` |
| `tailscale-ws-RELEASE-linux-ARCH.linked.txt` | each Go module of the links (`go version -m`), its owner, its licence and its source asset |
| `tailscale-ws-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

For Windows amd64 (the pseudo-host `windows-amd64`):

| Asset | Member or contents |
| --- | --- |
| `tailscale-ws-RELEASE-windows-amd64.zip` | `tailscaled.exe`, `tailscale.exe`, `wintun.dll`, `LICENSE` (Tailscale), `wintun-LICENSE.txt` |
| `tailscale-ws-RELEASE-windows-amd64-setup.exe` | the overlay installer (NSIS, `installer.nsi`) |
| `tailscale-ws-RELEASE-windows-amd64.linked.txt` | each Go module of the links, the stub of NSIS, `wintun.dll` |
| `tailscale-ws-RELEASE-windows-amd64.components.txt` | each package of Alpine in the build |

The Windows files have no bare asset and no image. Each one is in
`SHA256SUMS` and the Sigstore bundle signs it. There is no Authenticode
signature (the owner, 2026-12-10): Windows SmartScreen can warn.

The source, one copy for all hosts: `vVERSION.tar.gz` (the tag of
upstream), each patch of `patches/`, `tailscale-ws-VERSION-vendor.tar.xz`
(the source of each Go module of the links and of the tests of the
patches: `go mod vendor` after the patches, with no `tool` directive and
no gokrazy appliance; see "Build"), and
`goGOVERSION.src.tar.gz` with its signature `.asc`, and the source asset
of each other `[[dep]]` (`wintun-WINTUNVERSION.zip`,
`nsis-NSISVERSION-src.tar.bz2`).

## Version

`tailscale --version` gives the short version of upstream (`VERSION`) on
its first line. The long version is `VERSION-tCOMMIT-gQUEUE`: `COMMIT` is
the commit of upstream, `QUEUE` is the patch queue. The line `other
commit` (and `extraGitCommit` of `tailscale version --json`) gives the
full ID of the queue: the git tree ID of `pkgs/tailscale-ws/patches`.
Get it from this repository:

```sh
git rev-parse HEAD:pkgs/tailscale-ws/patches
```

`derper --version` gives the long version.

## Knobs

Set a knob in the environment of `tailscaled` (for example a systemd
drop-in with `Environment=`). Each knob is read at the start or at each
new DERP connection.

| Knob | Default | Patch | Effect |
| --- | --- | --- | --- |
| `TS_DERP_WS_REGIONS` | empty | P2 | A comma-separated list of DERP region IDs. A listed region dials `wss://HOSTNAME/derp` (WebSocket); each other region keeps the HTTP upgrade to DERP. |
| `TS_DERP_WRITE_QUEUE_DEPTH` | `256` | P4 | The depth of the write queue to one DERP region, 1 to 65536 (upstream: 32). A bad value is logged and gives 256. |
| `TS_PREFER_DERP_REGION` | unset | P5 | The preferred home DERP region, as `tailscale debug force-prefer-derp` sets it, at each start. netcheck makes it home when the region is in the DERP map and can serve DERP, also with no latency sample (a WebSocket-only region has no STUN). |
| `TS_DEBUG_DERP_WS_CLIENT` | unset | upstream | `true` sends each DERP region over WebSocket. |
| `TS_DEBUG_UDP_RECV_RING_MB` | `32` | P7, P8 | The size in MiB of the receive ring of each UDP socket (with the spread: of each address family), 0 to 1024. `0` reads the socket in the goroutine of wireguard-go, as upstream. Linux only. |
| `TS_DEBUG_UDP_RX_STATS` | `true` | P9 | Logs the options of each UDP socket once (GRO, SO_RCVBUF), and the drops of the kernel at most every 10 s. Linux only. |
| `TS_DEBUG_NETSTACK_TCP_RX_BUF_MB` | `8` | P10 | The first receive buffer of a netstack TCP connection in MiB (upstream: 1). `0` gives upstream. Linux only. |
| `TS_DEBUG_NETSTACK_TCP_RX_BUF_MAX_MB` | `32` | P10 | The largest receive buffer of a netstack TCP connection in MiB (upstream: 8). `0` gives upstream. Linux only. |
| `TS_DEBUG_UDP_SPREAD_SOCKETS` | `0` | P11, P12 | The number of sockets of each address family over which the kernel spreads the received datagrams, 0 to 64. `0` and `1` are off. `8` is the measured value. Linux only; needs the ring of P7 and P8. |
| `TS_DEBUG_UDP_SPREAD_REORDER_US` | `1000` | P16 to P18 | With the spread only: the longest time in microseconds that the reorder stage holds a WireGuard message after a gap in its counters, 0 to 100000. `0` turns the stage off (the sort of P12 in one read stays). |
| `TS_DEBUG_UDP_SPREAD_REORDER_PKTS` | `256` | P17, P18 | With the spread only: the most messages that the reorder stage holds (and 2 KiB for each), 1 to 4096. When it holds more, it releases the oldest ones in counter order. |
| `TS_DEBUG_NETSTACK_TCP_STATS` | `true` | P13 | Logs one line for each forwarded inbound TCP connection of 1000 segments or more at its close: drops, zero windows, receive buffer, RTT. |
| `TS_DERP_WS_FALLBACK` | unset (`off`) | P14, P15 | `on`: the node does not answer a disco ping that arrives over UDP while its home DERP region is private (ID 900 or more) and in `TS_DERP_WS_REGIONS`; each peer, also a stock one, then sends to it over DERP. `auto`: the same, only in a window after the direct path looks shaped or lossy (the four knobs below). `off`, `0`, `false` or unset: stock. Another value is logged and gives `off`. |
| `TS_DERP_WS_FALLBACK_WINDOW` | `60` | P15 | The length in seconds of a window of `auto`, 5 to 3600. |
| `TS_DERP_WS_FALLBACK_RTT_FACTOR` | `2` | P15 | 1.1 to 100. A disco ping to the direct path in use is slow when its RTT is more than this factor times the base and more than `TS_DERP_WS_FALLBACK_RTT_MS` above the base. The base is the smallest RTT of the last 64 pongs of the path. |
| `TS_DERP_WS_FALLBACK_RTT_MS` | `30` | P15 | 0 to 10000. The smallest increase in milliseconds above the base for a slow ping. |
| `TS_DERP_WS_FALLBACK_BAD` | `3` | P15 | A window starts when this many of the last 4 pings of the path are lost or slow, 1 to 4. |

The server half: `derper` is the stock `derper` of the same tag. Its
queue for each client is the knob of upstream
`TS_DEBUG_DERP_PER_CLIENT_SEND_QUEUE_DEPTH` (GitHub #34 used 512).

## Patches

Each patch has one or more `git format-patch` files. Its message gives the file
and the function of upstream that it changes, the reason, the evidence,
the test that pins it, and when to drop it. The build applies the
patches in order with `git apply` and stops when a patch does not
apply. It then runs the test of each patch:

```sh
TS_DISABLE_FEATURE=captiveportal,portmapper TS_PANIC_IF_HIT_MAIN_CONTROL=1 \
  GOFLAGS=-tags=ts_debug_websockets CGO_ENABLED=0 go test -count=1 -run '^TestRelayPatch' -v \
  ./cmd/tailscaled ./control/controlclient ./control/controlhttp ./control/ts2021 \
  ./derp ./derp/derphttp ./derp/derpserver ./health ./ipn/ipnlocal ./ipn/ipnstate \
  ./net/batching ./net/controlrelay ./net/netcheck ./net/netmon ./net/tsdial ./net/wsconn \
  ./ssh/tailssh ./tailcfg ./tsnet ./tstest/integration ./tstest/integration/testcontrol \
  ./util/osuser ./wgengine ./wgengine/magicsock ./wgengine/netstack
```

| Patch | Upstream file | Default | Test | Drop when |
| --- | --- | --- | --- | --- |
| P1 `0001-p1-websocket-each-goos.patch` | `derp/derphttp/websocket.go`, `websocket_stub.go` | compiled in (tag `ts_debug_websockets`) | `TestRelayPatchP1WebsocketOnEachGOOS` | upstream compiles the client on each GOOS (tailscale/tailscale#14170) |
| P2 `0002-p2-ws-regions.patch` | `derp/derphttp/derphttp_client.go` (`useWebsockets`) | off (knob empty) | `TestRelayPatchP2WebsocketRegions` | upstream has a WebSocket field for each region |
| P3 `0003-p3-keep-ws-on-rebind.patch` | `wgengine/magicsock/derp.go` (`maybeCloseDERPsOnRebind`) | on | `TestRelayPatchP3KeepWebsocketOnRebind` | upstream fixes tailscale/tailscale#22589 |
| P4 `0004-p4-derp-write-queue-depth.patch` | `wgengine/magicsock/derp.go` (`derpWriteQueueDepth`) | on (256) | `TestRelayPatchP4WriteQueueDepth` | upstream makes the queue deep enough or a knob |
| P5 `0005-p5-prefer-derp-region.patch` | `wgengine/magicsock/magicsock.go` (`NewConn`), `net/netcheck/netcheck.go` (`addReportHistoryAndSetPreferredDERP`) | off (knob unset) | `TestRelayPatchP5PreferDERPRegion` | upstream keeps a preferred region in a pref and selects it with no sample |
| P6 `0006-p6-wsconn-no-read-limit.patch` | `net/wsconn/wsconn.go` (`NetConn`) | on | `TestRelayPatchP6NetConnLargeMessage` | tailscale/tailscale#22293 is in upstream |
| P7 `0007-p7-udp-recv-ring.patch` | `wgengine/magicsock/magicsock.go` (`connBind.Close`, the ring generation) | on (32 MiB) | `TestRelayPatchP7RecvRing` | with P8 |
| P8 `0008-p8-udp-recv-ring-drain.patch` | `wgengine/magicsock/magicsock.go` (`mkReceiveFunc`) | on (Linux) | `TestRelayPatchP8Drain`, `TestRelayPatchP8ReadFunc` | upstream reads the UDP socket ahead of wireguard-go |
| P9 `0009-p9-udp-rx-stats.patch` | `wgengine/magicsock/magicsock.go` (`bindSocket`, `mkReceiveFunc`), new files in `net/batching` | on | `TestRelayPatchP9RxStats` | upstream logs the drops of a socket |
| P10 `0010-p10-netstack-tcp-rx-buf.patch` | `wgengine/netstack/netstack.go` (`setTCPBufSizes`, the forwarder) | on (8 MiB to 32 MiB, Linux) | `TestRelayPatchP10TCPRXBuf` | upstream gives netstack TCP a larger receive buffer |
| P11 `0011-p11-udp-spread.patch` | `wgengine/magicsock/magicsock.go` (`NewConn`, `listenGroup`), `reuseport_test.go` | off (knob 0) | `TestRelayPatchP11SpreadCounts` | upstream spreads one flow when SO_RCVBUFFORCE is refused |
| P12 `0012-p12-udp-spread-ring.patch` | `wgengine/magicsock/magicsock.go` (`connBind.Close`), the files of P7 and P8 | off (with P11) | `TestRelayPatchP12Spread` | with P11 |
| P13 `0013-p13-netstack-tcp-stats.patch` | `wgengine/netstack/netstack.go` (`acceptTCP`) | on | `TestRelayPatchP13TCPStats` | upstream logs the counters of a forwarded connection |
| P14 `0014-p14-derp-ws-fallback.patch` | `wgengine/magicsock/magicsock.go` (`NewConn`, `handlePingLocked`), new file in `derp/derphttp` | off (knob unset) | `TestRelayPatchP14Gate`, `TestRelayPatchP14StockSender` | upstream keeps inbound traffic on DERP for a node with a shaped UDP path |
| P15 `0015-p15-derp-ws-fallback-auto.patch` | `wgengine/magicsock/endpoint.go` (`handlePongConnLocked`, `discoPingTimeout`), the file of P14 | off (with P14) | `TestRelayPatchP15AutoDetector`, `TestRelayPatchP15AutoStockSender` | with P14 |
| P16 `0016-p16-spread-reorder.patch` | none (new file `relaypatch_reorder.go`) | off (with P11) | `TestRelayPatchP16Reorder` | with P11 and P12 |
| P17 `0017-p17-spread-reorder-bound.patch` | none (the file of P16, new file) | off (with P11) | `TestRelayPatchP17ReorderBound` | with P16 |
| P18 `0018-p18-spread-reorder-ring.patch` | none (the files of P7 and P12, new file) | off (with P11); 1000 us when the spread is on | `TestRelayPatchP18ReorderRing` | with P11 and P12 |
| P19 `0019-p19-spread-reorder-proof.patch` | none (a test hook in the file of P8) | test only | `TestRelayPatchP19ReorderProof` | with P16 to P18 |
| P20 `0020-p20-status-rx-drops.patch` | `ipn/ipnstate/ipnstate.go`, `wgengine/magicsock/magicsock.go` (`UpdateStatus`) | status JSON only | `TestRelayPatchP20StatusJSON` | upstream reports the counter in status JSON |
| P21 [SSH](ssh.md) | `ssh/tailssh`, `util/osuser` | Linux synthetic user | `TestRelayPatchP21Lookup`, `TestRelayPatchP21Login` | upstream resolves a synthetic user once with fresh checks |
| P22 [Ephemeral](ephemeral.md) | daemon, control client, status and node | off | `TestRelayPatchP22Ephemeral` | upstream preserves and reports ephemeral enrollment |
| P23 [Control](control.md) | tsnet and the control transports | userspace only | `TestRelayPatchP23Control` | upstream supports a scoped control route |
| P24 [Userspace](userspace.md) | daemon, tsnet and network monitor | opt-in on Linux | `TestRelayPatchP24Browser` | upstream has socket-free browser enrollment |
| P25 [DERP](derp-performance.md) | DERP client and magicsock writer | queued packets | `TestRelayPatchP25Frames` | upstream batches complete frames within the limit |
| P26 [Peer SSH](peer-ssh.md) | userspace command | off | `TestRelayPatchP26Peer` | upstream can run one pinned command through the netstack |
| P27 [Map recovery](userspace.md) | control client and health tracker | userspace | `TestRelayPatchP27MapFresh`, `TestRelayPatchP27Recovery` | upstream waits for the current stream to deliver a map |
| P28 [Transfer](peer-ssh.md) | userspace tests | test only | `TestRelayPatchP28Transfer` | with P26 |
| P29 [DERP server](derp-performance.md) | DERP server tests | test only | `TestRelayPatchP29` | with P25 |
| P30 [Trial and timing](userspace.md#trial-and-timing) | userspace client | off | `TestRelayPatchP30Trial`, `TestRelayPatchP30Output` | upstream supports isolated trials, timing and exit reporting |
| P31 [Device approval](userspace.md#approval-and-session-state) | browser session | off | `TestRelayPatchP31DeviceApproval`, `TestRelayPatchP31DeviceRevoked` | upstream checks the current authorized self map before peer access |
| P32 [Browser confirmation](control.md#browser-confirmation-p32) | control client | browser profile only | `TestRelayPatchP32MissingPath`, `TestRelayPatchP23Control` | upstream checks the same identity after a missing approval path |
| P33 [Forward admission](control.md#automatic-admission) | control relay | off | `TestRelayPatchP33Renewal`, `TestRelayPatchP33Expiry` | upstream supports automatic admission for the selected forwarder |
| P34 [Native relay](control.md#automatic-admission) | Linux daemon and userspace command | off | `TestRelayPatchP34Daemon`, `TestRelayPatchP34UserspaceAdmission` | upstream supports both entry points and the supervisor exit status |

PodUtils/static-pkgs#45 gave the queue as P7 to P11. A source file has
at most 500 lines (`AGENTS.md`), thus its P7 (the ring) is P7 (the ring)
and P8 (the drain goroutine) here, and its P10 (the spread) is P11 (the
sockets and the BPF program) and P12 (the shared ring and the sort). Its
P8, P9 and P11 are P9, P10 and P13 here. Two changes of the review: P9
logs no socket line on a GOOS other than Linux, and P10 keeps the
upstream buffers on a GOOS other than Linux (the evidence is of Linux).

### Read the Linux UDP drop counter

Use `tailscale status --json` and read the top-level field
`UDPReceiveQueueDrops`. It is the same process counter as
`magicsock_udp_rxq_overflows` in `tailscale debug metrics`. A zero value
means the counter is available and no drops were reported. The field
is absent if no socket has registered a counter, also on non-Linux hosts.
It counts drops that the kernel reports from full UDP receive queues;
it does not count other packet loss or measure throughput. Use samples
from the same daemon process for a delta. A restart resets the counter.
`TS_DEBUG_UDP_RX_STATS=false` turns off the log, not this counter.
Both the daemon and the CLI must include P20 to print the field.

### P7 to P13: the receive path of a capped UDP socket (GitHub #43)

A node that cannot force SO_RCVBUF (no CAP_NET_ADMIN: a container, a
Google Colab runtime) keeps a UDP socket of 416 KiB. On a path of high
bandwidth-delay product, a burst fills it, and the kernel drops the
rest (Udp RcvbufErrors). Measured in a lab (receiver unprivileged and
in userspace networking, RTT 140 ms, iperf3 10 s, MB/s of the app):

| Build | 1 stream | 4 streams |
| --- | --- | --- |
| P1 to P6 | 4.0 to 4.6 | 2.7 to 3.3 |
| P7 and P8 alone | 5.95 | 3.72 |
| P7 to P13, `TS_DEBUG_UDP_SPREAD_SOCKETS=8` | 23.3 to 24.7 | 41.6 to 97.9 |

The spread (P11, P12) is off by default. On a Google Colab runtime (RTT 62 ms from a
fleet host, direct path) the limit is not the socket: inbound UDP to
the VM is held at about 16 to 17 Mbit/s for all flows together, with
no drop at the socket or in netstack. There the spread reorders the
datagrams across sockets, and 128 MiB went at 1.30 MB/s with the spread
on, against 1.96 to 2.03 with P7 to P13 at their defaults and 2.00 to
2.05 with upstream. Set the knob to 8 on a host whose receive socket is
the limit (P9 logs its drops). P12 sorts the datagrams of one read, not
across two reads; P16 to P19 put them in order across reads (below).
The message of each patch has the rest of the evidence.

### P16 to P19: the reorder stage of the spread

With the spread, the drain goroutines of the sockets put the datagrams
of one flow into the shared ring out of order across reads, and the
inner TCP counts each reordering as a loss (#45 on Colab: thousands of
`reord_seen` at the sender, a third of the throughput). The reorder
stage is in the read of the shared ring, before wireguard-go. For each
WireGuard receiver index, it releases the transport messages in counter
order. It holds a message that comes after a gap until the gap fills,
for at most `TS_DEBUG_UDP_SPREAD_REORDER_US` (1 ms). When the gap does
not fill, it releases the held messages in counter order and moves past
the gap; a later message with a lower counter goes at once. It holds at
most `TS_DEBUG_UDP_SPREAD_REORDER_PKTS` messages (256) and 2 KiB for
each, and a state for at most 1024 receiver indexes. It drops no
message. Other messages (handshakes, disco) pass at once. WireGuard
accepts out-of-order counters; the stage is for the inner TCP. The
metrics `magicsock_udp_spread_reorder_held`, `_late`, `_gap_timeout`
and `_forced` count its work.

Measured on this host (2026-12-11, 4 vCPU, loopback, no netem: no
delay, no shaping; `TestRelayPatchP19ReorderProof/tcp` with
`TS_TEST_REORDER_TCP=1`): two magicsock stacks in one process, the
receiver with SO_RCVBUF 416 KiB, 128 MiB over one TCP connection of
two gVisor stacks, 4 runs. Out of order: the TCP data segments that
reach the receiver below the highest sequence number.

| Build | MB/s | Out of order | Fast retransmits |
| --- | --- | --- | --- |
| spread off | 55.3 to 91.8 (one run 0.9, a stall) | 0.1 to 0.9 % | 2 |
| spread 8, stage off | 27.6 to 42.3 | 36.2 to 38.5 % | 3585 to 3816 |
| spread 8, stage 500 us | 139.0 to 171.5 | 0.15 to 0.36 % | 5 to 9 |
| spread 8, stage 1000 us | 96.7 to 169.6 | 0.08 to 1.03 % | 2 to 5 |
| spread 8, stage 2000 us | 101.4 to 150.3 | 0.12 to 0.23 % | 1 to 3 |
| spread 8, stage 5000 us | 90.8 to 163.9 | 0.01 to 0.67 % | 1 to 3 |

With an interleave across 4 sockets (`TestRelayPatchP19ReorderProof/stacks`),
wireguard-go gets each counter of 3000 pings in order with the stage,
and 49 to 93 out of order without it. Not measured: a path with delay,
a Colab runtime, the lab of #45. The spread stays off by default.

### P14 and P15: the fallback to the private WebSocket DERP region

On a Google Colab runtime, inbound UDP to the VM is held at about 16 to
17 Mbit/s, and the socket counts no drop (#45). DERP over WebSocket
(TCP) to a private region gave 38 and 37 Mbit/s (#34). A peer selects a
UDP path only after a disco pong over that path. With
`TS_DERP_WS_FALLBACK=on`, the node does not answer a disco ping that
arrives over UDP (direct or through a peer relay). Thus each peer, also
a stock Tailscale, sends to the node over DERP, through the home region
of the node. The node keeps its own disco pings, so its sends to a peer
can stay on a direct path. The gate applies only while the home region
is private (ID 900 or more) and in `TS_DERP_WS_REGIONS` (P2): never a
public relay. Set `TS_PREFER_DERP_REGION` (P5) to make the private
region home. A peer that has a direct path when the gate opens keeps it
for at most about 11.5 s (its trust of 6.5 s and a ping timeout of
5 s); in that time it sends each packet over UDP and over DERP.

`TS_DERP_WS_FALLBACK=auto` opens the gate for a window. The signal is
the heartbeat disco pings of the node to the direct path in use (each
3 s while the node sends): each pong comes back over the inbound UDP
path. A ping is bad when its pong is lost, or when its RTT is more than
2 times the base and more than 30 ms above it (#45: 61 ms rose to 150
ms under the shaping). Three bad pings of the last four open the gate
for 60 s. After the window the peers go back to the direct path, and
the pings decide again. The drops of the socket (P9) are not a signal:
on Colab they stay zero. The thresholds are not measured on Colab.

The local proof (`TestRelayPatchP14StockSender`, in one process: a DERP
server with WebSocket and STUN on 127.0.0.1, region 900, a stock sender,
a receiver with `on`): for 8 s the sender has no direct path, the
receiver answers no ping over UDP (81 pings), and 500 of 500 data
packets arrive over DERP, 0 over UDP. With the knob off, or with home
region 1: a direct path, 500 of 500 over UDP.
`TestRelayPatchP15AutoStockSender` (`auto`, a window of 10 s): the stock
sender used DERP after 6.5 s and the direct path again after 10.1 s.

The tests of P3 and P6 fail on upstream v1.106.4 (measured 2026-12-10). To check that upstream
carries a patch, run `git apply --reverse --check PATCH` in the tree of a
new tag.

Not in this release: more than one UDP flow (source port) for one peer
pair at the sender; the spread with the reorder stage on by default
(it waits for a measurement on a path with delay and on Colab); several WebSocket connections for each
region (with a patch of `derper`), and a merge of queued frames. T-033
calls the last two P8 and P9; P7 to P19 took those numbers, and each
gets a new number when it is made. P14 and P15 give the loss-aware
second road of GitHub #34 (its P7): for all peers of the node, from the
receiver. The scheduled build of each tag of upstream
is the next step of T-033 (the rulings of the owner of 2026-12-10,
`docs/decisions.md`).

## Windows

The installer needs the stock Tailscale for Windows (the MSI of
upstream) in `C:\Program Files\Tailscale` (or `/D=DIR`). As
administrator:

```bat
tailscale-ws-RELEASE-windows-amd64-setup.exe /S /TS_PREFER_DERP_REGION=900 /TS_DERP_WS_REGIONS=900
```

It stops the service `Tailscale` (`net stop`), keeps each stock file
`tailscaled.exe`, `tailscale.exe` and `wintun.dll` as `NAME.prev` (see
"The stock files"), copies the files of tailscale-ws, writes the manifest
`tailscale-ws-overlay.txt`, and starts the service. It writes a knob to
`%ProgramData%\Tailscale\tailscaled-env.txt` only when the command line
gives it (`/KNOB=VALUE`; `/KNOB=` removes the line); each other line of
the file stays. Values: digits (and commas for `TS_DERP_WS_REGIONS`);
another value stops the installer before a change. There is no default
region. The uninstaller (`tailscale-ws-uninstall.exe`, also in "Apps")
stops the service, puts the stock files back (see "The stock files") and
starts the service; it does not change `tailscaled-env.txt`. An update
of the stock Tailscale replaces the files of tailscale-ws: run the
installer again. Exit codes: 2 a bad knob value or no stock Tailscale, 3
the service does not start, 4 a file cannot be renamed or deleted, 5
`tailscaled-env.txt` cannot be written, 6 `tailscale-ws-overlay.txt`
cannot be written. The first error gives the exit code.

### The stock files

The manifest `tailscale-ws-overlay.txt` (in the directory of Tailscale)
has one line `NAME SIZE TIMEHIGH TIMELOW` for each file that the
installer copied: the size in bytes and the last write time (FILETIME)
of the copy. An installed file is the file of the overlay only when its
size and its last write time are the same as in its line. An update of
the stock Tailscale writes new files, so their line is not the same.
The installer uses only instructions of NSIS (no plug-in): `FileSeek`
and `GetFileTime`. It does not compare versions: `tailscaled.exe` and
`tailscale.exe` of tailscale-ws have no version resource, and
`wintun.dll` of tailscale-ws can have the same version as the stock
`wintun.dll`.

| Step | `NAME` is the file of the overlay | `NAME` is a stock file |
| --- | --- | --- |
| Install | `NAME.prev` stays | `NAME` replaces `NAME.prev` |
| Uninstall | `NAME.prev` goes back as `NAME` | `NAME` stays, `NAME.prev` is deleted |

With no manifest (an overlay before T-039, `tailscale-ws-1.106.4.1`),
the installer keeps each `NAME.prev`, and the uninstaller puts each
`NAME.prev` back: the behaviour of that release. The installer deletes
the manifest before it copies the files and writes it after the copy, so
a stop between the two keeps each `NAME.prev`. The uninstaller deletes
the manifest when each step passes.

`wintun.dll` is the unmodified `bin/amd64/wintun.dll` of
`wintun-WINTUNVERSION.zip` (the `[[dep]]` wintun) of WireGuard LLC (Prebuilt Binaries License,
`wintun-LICENSE.txt`). The programs load it at run time; they do not
import it.

The build compiles both programs from the same patched tree with
`GOOS=windows GOARCH=amd64 CGO_ENABLED=0`, the same tags and `-X`
stamps, and compiles the tests of the patches for Windows. NSIS (the
`[[dep]]` nsis) comes from its source (Alpine has no package `nsis`): `makensis` with
GNU libiconv (the iconv of musl refuses `CP1252//TRANSLIT`), the stubs
and plug-ins with i686 MinGW, with `SOURCE_DATE_EPOCH`. The installer
uses the zlib stub (zlib/libpng licence). Two compiles give the same
bytes. `check-windows.sh` (from `check.sh`) checks the members of the
zip, runs `scripts/check-pe.py` (AMD64 for the programs, i386 for the
stub of the installer, only system DLLs, no import of `wintun.dll`, no
certificate table) in place of `check-static.sh`, compares `wintun.dll`
with the zip, and finds the long version in each program. It runs
`tailscale.exe --version` and `tailscaled.exe --version` under wine
(T-036): the `wine` of the host, else wine of Alpine in a container of
`build.image` (`apk add wine`, then the programs run with no network).
Each must give the short version, the commit of upstream and the long
version. The same wine runs `check-installer.sh` (T-039, about 20
seconds): the installer and the uninstaller in silent mode in a new wine
prefix, with a fake stock Tailscale (small files) in `C:\tsw` and no
service `Tailscale` (so each run gives the exit code 3). It checks eight
cases: no stock Tailscale (exit 2); the first install (each `NAME.prev`
is the stock file, a knob in `tailscaled-env.txt`); a bad knob value
(exit 2, no change); a reinstall over the overlay (`NAME.prev` stays); a
reinstall over a newer stock Tailscale (the newer files become
`NAME.prev`); an uninstall (the stock files go back); an uninstall after
an update of the stock Tailscale (the newer stock files stay, no
`NAME.prev`); a reinstall with no manifest (`NAME.prev` stays). Only
with no `wine` and no `docker` command does it tell so and skip the
steps under wine.

## Use

```sh
tailscaled --version
TS_DERP_WS_REGIONS=900 tailscaled --state=/var/lib/tailscale/tailscaled.state
```

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball of the tag, that the tag `vVERSION` is the commit of `pkg.toml`,
and that each file of the commit has the same bytes in the tarball. It
applies the patches. It checks the SHA-256 and the signature of
`goGOVERSION.src.tar.gz` (the Google Linux Packages Signing Authority,
`EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796`) and builds that Go with the
Go of Alpine as the bootstrap toolchain (`go.mod` asks for a newer Go than
the Go of Alpine). It runs `go mod vendor` (each module checked
against `go.sum`) and `go mod verify` with a copy of `go.mod` that has no
`tool` directive (`-modfile`, the same `go.sum`): the modules of the tools
of upstream (golangci-lint, frizbee) are not in `vendor/`. The copy of
the tree for `go mod vendor` has no `gokrazy/tsapp*`,
`gokrazy/natlabapp*`, `gokrazy/gokrazy_test.go` and
`tstest/natlab/vmtest` (`VENDOR_SKIP` of `build.sh`): the gokrazy
appliances and their kernel and firmware images are not in the build
(the vendor asset: 59.8 MB with them, 14.3 MB without, 2026-12-10). A
new or removed path of that kind stops the build. It builds from
`vendor/` with the `go.mod` of upstream, `-mod=vendor` and
`GOPROXY=off`: a module of the links that `vendor/` does not hold stops
the build, and each module of `go version -m` of each program must be in
`vendor/modules.txt`. The
version comes from `cmd/mkversion` of upstream (`build_dist.sh`) with
`TS_VERSION_LONG`, and goes into the binaries with `-X
tailscale.com/version...`. `go build` runs with `CGO_ENABLED=0`,
`-trimpath`, `-buildvcs=false` and the tag `ts_debug_websockets`. The
build checks that the binaries are static and their version, and writes
`linked.txt` from `go version -m`.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each binary (short, long
and the patch queue), a start of `tailscaled` in userspace mode with the
state in memory (`tailscale status` gives `NeedsLogin`; no root, no
login), `tailscale --version` in a `scratch` container with no network,
and `scripts/pkg.py linked`.

## Hosts

amd64, arm64 and i686 build in the container of the host (i686: the
image of linux/386 on an amd64 runner). armv7, armv6, riscv64, ppc64le,
s390x and loongarch64 are in `build.cross`: the Go cross compiler
(`GOARCH` arm with `GOARM` 7 or 6, riscv64, ppc64le, s390x, loong64)
builds them in the container of amd64. For these hosts the tests of the
patches run for amd64 and compile for the host (`go test -c`), and
qemu-user (`scripts/binfmt.sh`) runs the programs of the host in the
build and in `check.sh`. armv6 runs with the CPU arm1176 of qemu-user
(ARMv6, VFPv2, no NEON). The build checks `GOARCH` (and `GOARM`) of
each program with `go version -m`. windows-amd64 is a pseudo-host: it
builds in the container of amd64.

## Licence

Tailscale is BSD-3-Clause. The patches are BSD-3-Clause, as the files
that they change. The Go modules of the links are Apache-2.0,
BSD-3-Clause, MIT, BSD-2-Clause, ISC (`coder/websocket`) and `FTL OR
GPL-2.0-or-later` (`golang/freetype`) (the column LICENCE of
`linked.txt`). The vendor asset holds the source of each module of the
links (and of the tests of the patches), not the test-only kernel and
firmware images of the gokrazy appliances. The Go
standard library is BSD-3-Clause. `wintun.dll` (Windows) is under the
Prebuilt Binaries License of WireGuard LLC: it permits redistribution
only beside software that uses it through the API of `wintun.h`. The
stub of NSIS in the installer is zlib/libpng.

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
