# tailscale-ws

`tailscaled`, `tailscale` and `derper` of Tailscale at the version of
`pkg.toml` (`version`), built from the release tag `vVERSION` of upstream
with the patch queue of `patches/` (P1 to P11), fully static (the Go of
the `[[dep]]` go of `pkg.toml`, `CGO_ENABLED=0`),
for a Linux host (each of `hosts` in `pkg.toml`), and `tailscaled.exe`
and `tailscale.exe` for Windows amd64 with an overlay installer. The patches add DERP
over WebSocket for each region, keep a WebSocket DERP connection across
a rebind, and make the DERP write queue deeper (T-033, GitHub #34).
`pkgs/tailscale` stays the stock binary of upstream.

The binaries hold no deployment configuration: no DERP region, no host
name and no tailnet name. With no knob set, they behave as upstream plus
P3 (the rebind fix), P4 (a write queue of 256) and P6 (no WebSocket read
limit).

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
| `TS_DEBUG_UDP_RECV_RING_MB` | `32` | P7 | The size in MiB of the receive ring of each address family, 0 to 1024. `0` reads the socket in the goroutine of wireguard-go, as upstream. |
| `TS_DEBUG_UDP_RX_STATS` | `true` | P8 | Logs the options of each UDP socket once (GRO, SO_RCVBUF), and the drops of the kernel at most every 10 s. |
| `TS_DEBUG_NETSTACK_TCP_RX_BUF_MB` | `8` | P9 | The first receive buffer of a netstack TCP connection in MiB (upstream: 1). `0` gives upstream. |
| `TS_DEBUG_NETSTACK_TCP_RX_BUF_MAX_MB` | `32` | P9 | The largest receive buffer of a netstack TCP connection in MiB (upstream: 8). `0` gives upstream. |
| `TS_DEBUG_UDP_SPREAD_SOCKETS` | `0` | P10 | The number of sockets of each address family over which the kernel spreads the received datagrams, 0 to 64. `0` and `1` are off. `8` is the measured value. Linux only; needs P7. |
| `TS_DEBUG_NETSTACK_TCP_STATS` | `true` | P11 | Logs one line for each forwarded inbound TCP connection of 1000 segments or more at its close: drops, zero windows, receive buffer, RTT. |

The server half: `derper` is the stock `derper` of the same tag. Its
queue for each client is the knob of upstream
`TS_DEBUG_DERP_PER_CLIENT_SEND_QUEUE_DEPTH` (GitHub #34 used 512).

## Patches

Each patch is one `git format-patch` file. Its message gives the file
and the function of upstream that it changes, the reason, the evidence,
the test that pins it, and when to drop it. The build applies the
patches in order with `git apply` and stops when a patch does not
apply. It then runs the test of each patch:

```sh
go test -tags ts_debug_websockets -run '^TestRelayPatch' -v ./derp/derphttp ./net/netcheck ./net/wsconn ./net/batching ./wgengine/magicsock ./wgengine/netstack
```

| Patch | Upstream file | Default | Test | Drop when |
| --- | --- | --- | --- | --- |
| P1 `0001-p1-websocket-each-goos.patch` | `derp/derphttp/websocket.go`, `websocket_stub.go` | compiled in (tag `ts_debug_websockets`) | `TestRelayPatchP1WebsocketOnEachGOOS` | upstream compiles the client on each GOOS (tailscale/tailscale#14170) |
| P2 `0002-p2-ws-regions.patch` | `derp/derphttp/derphttp_client.go` (`useWebsockets`) | off (knob empty) | `TestRelayPatchP2WebsocketRegions` | upstream has a WebSocket field for each region |
| P3 `0003-p3-keep-ws-on-rebind.patch` | `wgengine/magicsock/derp.go` (`maybeCloseDERPsOnRebind`) | on | `TestRelayPatchP3KeepWebsocketOnRebind` | upstream fixes tailscale/tailscale#22589 |
| P4 `0004-p4-derp-write-queue-depth.patch` | `wgengine/magicsock/derp.go` (`derpWriteQueueDepth`) | on (256) | `TestRelayPatchP4WriteQueueDepth` | upstream makes the queue deep enough or a knob |
| P5 `0005-p5-prefer-derp-region.patch` | `wgengine/magicsock/magicsock.go` (`NewConn`), `net/netcheck/netcheck.go` (`addReportHistoryAndSetPreferredDERP`) | off (knob unset) | `TestRelayPatchP5PreferDERPRegion` | upstream keeps a preferred region in a pref and selects it with no sample |
| P6 `0006-p6-wsconn-no-read-limit.patch` | `net/wsconn/wsconn.go` (`NetConn`) | on | `TestRelayPatchP6NetConnLargeMessage` | tailscale/tailscale#22293 is in upstream |
| P7 `0007-p7-udp-recv-ring.patch` | `wgengine/magicsock/magicsock.go` (the receive funcs of `connBind`) | on (32 MiB) | `TestRelayPatchP7RecvRing`, `TestRelayPatchP7ReadFunc` | upstream reads the UDP socket ahead of wireguard-go |
| P8 `0008-p8-udp-rx-stats.patch` | `wgengine/magicsock/magicsock.go`, new files in `net/batching` | on | `TestRelayPatchP8RxStats` | upstream logs the drops of a socket |
| P9 `0009-p9-netstack-tcp-rx-buf.patch` | `wgengine/netstack/netstack.go` (the TCP buffer options, the forwarder) | on (8 MiB to 32 MiB) | `TestRelayPatchP9TCPRXBuf` | upstream gives netstack TCP a larger receive buffer |
| P10 `0010-p10-udp-spread.patch` | `wgengine/magicsock/magicsock.go` (`listenGroup`), `reuseport_test.go` | off (knob 0) | `TestRelayPatchP10Spread`, `TestRelayPatchP10SpreadCounts` | upstream spreads one flow when SO_RCVBUFFORCE is refused |
| P11 `0011-p11-netstack-tcp-stats.patch` | `wgengine/netstack/netstack.go` (`forwardTCP`) | on | `TestRelayPatchP11TCPStats` | upstream logs the counters of a forwarded connection |

### P7 to P11: the receive path of a capped UDP socket (GitHub #43)

A node that cannot force SO_RCVBUF (no CAP_NET_ADMIN: a container, a
Google Colab runtime) keeps a UDP socket of 416 KiB. On a path of high
bandwidth-delay product, a burst fills it, and the kernel drops the
rest (Udp RcvbufErrors). Measured in a lab (receiver unprivileged and
in userspace networking, RTT 140 ms, iperf3 10 s, MB/s of the app):

| Build | 1 stream | 4 streams |
| --- | --- | --- |
| P1 to P6 | 4.0 to 4.6 | 2.7 to 3.3 |
| P7 to P11, P10 off | 5.95 (P7 alone) | 3.72 (P7 alone) |
| P7 to P11, `TS_DEBUG_UDP_SPREAD_SOCKETS=8` | 23.3 to 24.7 | 41.6 to 97.9 |

P10 is off by default. On a Google Colab runtime (RTT 62 ms from a
fleet host, direct path) the limit is not the socket: inbound UDP to
the VM is held at about 16 to 17 Mbit/s for all flows together, with
no drop at the socket or in netstack. There the spread reorders the
datagrams across sockets, and 128 MiB went at 1.30 MB/s with P10 on,
against 1.96 to 2.03 with P7 to P11 at their defaults and 2.00 to 2.05
with upstream. Set the knob to 8 on a host whose receive socket is the
limit (P8 logs its drops). The message of each patch has the rest of
the evidence.

The tests of P3 and P6 fail on upstream v1.106.4 (measured 2026-12-10). To check that upstream
carries a patch, run `git apply --reverse --check PATCH` in the tree of a
new tag.

Not in this release: P12 (a loss-aware second road), P13 (several
WebSocket connections for each region, with a patch of `derper`) and P14
(a merge of queued frames). These were P7 to P9 before P7 to P11 of
GitHub #43 took those numbers. The scheduled build of each tag of upstream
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
