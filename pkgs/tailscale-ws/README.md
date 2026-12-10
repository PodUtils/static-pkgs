# tailscale-ws

`tailscaled`, `tailscale` and `derper` of Tailscale 1.106.4, built from
the release tag `v1.106.4` of upstream with the patch queue of
`patches/` (P1 to P6), fully static (Go 1.27.4 with `CGO_ENABLED=0`),
for a Linux host (each of `hosts` in `pkg.toml`). The patches add DERP
over WebSocket for each region, keep a WebSocket DERP connection across
a rebind, and make the DERP write queue deeper (T-033, GitHub #34).
`pkgs/tailscale` stays the stock binary of upstream.

The binaries hold no deployment configuration: no DERP region, no host
name and no tailnet name. With no knob set, they behave as upstream plus
P3 (the rebind fix), P4 (a write queue of 256) and P6 (no WebSocket read
limit).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`1.106.4`, or `1.106.4.N` for a rebuild or a change of the queue):

| Asset | Member or contents |
| --- | --- |
| `tailscale-ws-RELEASE-linux-ARCH.tar.gz` | `./bin/tailscaled`, `./bin/tailscale`, `./bin/derper` |
| `tailscale-ws-RELEASE-linux-ARCH.linked.txt` | each Go module of the links (`go version -m`), its owner, its licence and its source asset |
| `tailscale-ws-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `v1.106.4.tar.gz` (the tag of
upstream), each patch of `patches/`, `tailscale-ws-1.106.4-vendor.tar.xz`
(the source of each Go module, `go mod vendor` after the patches, with
no `tool` directive of `go.mod`), and
`go1.27.4.src.tar.gz` with its signature `.asc`.

## Version

`tailscale --version` gives the short version of upstream (`1.106.4`) on
its first line. The long version is `1.106.4-tCOMMIT-gQUEUE`: `COMMIT` is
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
go test -tags ts_debug_websockets -run '^TestRelayPatch' -v ./derp/derphttp ./net/netcheck ./net/wsconn ./wgengine/magicsock
```

| Patch | Upstream file | Default | Test | Drop when |
| --- | --- | --- | --- | --- |
| P1 `0001-p1-websocket-each-goos.patch` | `derp/derphttp/websocket.go`, `websocket_stub.go` | compiled in (tag `ts_debug_websockets`) | `TestRelayPatchP1WebsocketOnEachGOOS` | upstream compiles the client on each GOOS (tailscale/tailscale#14170) |
| P2 `0002-p2-ws-regions.patch` | `derp/derphttp/derphttp_client.go` (`useWebsockets`) | off (knob empty) | `TestRelayPatchP2WebsocketRegions` | upstream has a WebSocket field for each region |
| P3 `0003-p3-keep-ws-on-rebind.patch` | `wgengine/magicsock/derp.go` (`maybeCloseDERPsOnRebind`) | on | `TestRelayPatchP3KeepWebsocketOnRebind` | upstream fixes tailscale/tailscale#22589 |
| P4 `0004-p4-derp-write-queue-depth.patch` | `wgengine/magicsock/derp.go` (`derpWriteQueueDepth`) | on (256) | `TestRelayPatchP4WriteQueueDepth` | upstream makes the queue deep enough or a knob |
| P5 `0005-p5-prefer-derp-region.patch` | `wgengine/magicsock/magicsock.go` (`NewConn`), `net/netcheck/netcheck.go` (`addReportHistoryAndSetPreferredDERP`) | off (knob unset) | `TestRelayPatchP5PreferDERPRegion` | upstream keeps a preferred region in a pref and selects it with no sample |
| P6 `0006-p6-wsconn-no-read-limit.patch` | `net/wsconn/wsconn.go` (`NetConn`) | on | `TestRelayPatchP6NetConnLargeMessage` | tailscale/tailscale#22293 is in upstream |

The tests of P3 and P6 fail on upstream v1.106.4. To check that upstream
carries a patch, run `git apply --reverse --check PATCH` in the tree of a
new tag.

Not in this release: P7 (a loss-aware second road), P8 (several
WebSocket connections for each region, with a patch of `derper`) and P9
(a merge of queued frames). The Windows assets with the installer and
the scheduled build of each tag of upstream are the next steps of T-033
(the rulings of the owner of 2026-12-10, `docs/decisions.md`).

## Use

```sh
tailscaled --version
TS_DERP_WS_REGIONS=900 tailscaled --state=/var/lib/tailscale/tailscaled.state
```

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball of the tag, that the tag `v1.106.4` is the commit of `pkg.toml`,
and that each file of the commit has the same bytes in the tarball. It
applies the patches. It checks the SHA-256 and the signature of
`go1.27.4.src.tar.gz` (the Google Linux Packages Signing Authority,
`EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796`) and builds Go 1.27.4 with the
Go of Alpine as the bootstrap toolchain (`go.mod` asks for go 1.27.4;
Alpine 3.24 has 1.26.12). It runs `go mod vendor` (each module checked
against `go.sum`) and `go mod verify` with a copy of `go.mod` that has no
`tool` directive (`-modfile`, the same `go.sum`): the modules of the tools
of upstream (golangci-lint, frizbee) are not in `vendor/`. It builds from
`vendor/` with the `go.mod` of upstream. The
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

amd64 and arm64 are the hosts in use. Go 1.27.4 cross-builds the three
binaries of the patched tree for i686, armv7, armv6, riscv64, ppc64le,
s390x and loongarch64 (`GOARCH` 386, arm, riscv64, ppc64le, s390x and
loong64). These hosts are not in `hosts` yet: no container build of them
has run.

## Licence

Tailscale is BSD-3-Clause. The patches are BSD-3-Clause, as the files
that they change. The Go modules of the links are Apache-2.0,
BSD-3-Clause, MIT, BSD-2-Clause, ISC (`coder/websocket`) and `FTL OR
GPL-2.0-or-later` (`golang/freetype`) (the column LICENCE of
`linked.txt`). The vendor asset holds the source of each module of the
module graph, also the MPL-2.0 modules that are not in the links. The Go
standard library is BSD-3-Clause.

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
