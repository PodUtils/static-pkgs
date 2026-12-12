# DERP client writes (P25 and P29)

The DERP writer of magicsock serves one region. Each call to
`derp.Client.Send` flushes one packet. A packet that fits in the writer
buffer uses one WebSocket message. P25 sends a group with one write on
both DERP transports. It applies to each host. It does not change
direct UDP, the DERP map, admission, or the selection of a fallback.

The writer waits for the first packet only. It takes more packets
from the queue in order until one of these conditions applies.

- No more packets are ready.
- The group has 16 packets or 16 KiB, including headers and keys.
- The next frame does not fit. The writer keeps it for the next group.
- The writer took a discovery packet.

For one packet, the writer calls the original `Send` method. This
includes a frame larger than 16 KiB. The packet limit stays at 64 KiB.
Only a group of two or more packets uses `SendBatch`. Each client can
keep one extra buffer of 16 KiB. P4 sets the queue depth. The server rate
limit applies to each packet. A failed write can lose a group. The
client reports the error and does not send the group again.

The [Worker protocol](https://tcp.ts.relay.ajam.dev/llms-full.txt)
specifies DERP frames in each binary WebSocket message. Each frame
has a type byte and a four-byte length in big-endian order.
`TestRelayPatchP25Frames` reads each frame in one 16 KiB write and
compares the bytes with separate sends. This checks the documented
format. It does not verify the deployed Worker.
The [SSH service](https://tcp.ssh.relay.ajam.dev/llms.txt)
has a different protocol. P25 adds no service address to the client.
The group limit follows the WebSocket writer in
[podssh #444](https://github.com/PodUtils/podssh/issues/444) and
[podcrates #338](https://github.com/PodUtils/podcrates/issues/338).
P25 cannot correct packet loss in the server queue.

## Repeat the check

Apply the patch queue to the pinned source. Run these commands at the
root of that source on each upgrade.

```sh
export CGO_ENABLED=0 GOMAXPROCS=2
go test -tags ts_debug_websockets -count=3 \
    -run '^TestRelayPatchP25|^TestClientSendRateLimiting' \
    ./derp ./derp/derphttp ./wgengine/magicsock
go test -tags ts_debug_websockets ./derp -run '^$' \
    -bench '^BenchmarkRelayPatchP25' -benchmem -benchtime=300ms -count=5
```

## Local measurements

The benchmark uses a TLS WebSocket on loopback. The receiver reads
one group of 1 or 12 packets of 1,200 bytes each. It returns one byte
after the last frame. The timer includes this reply. The baseline
calls the unchanged `Send` once per packet. The comparison calls `SendBatch`
once per group. The single-packet `SendBatch` row tests only the method.
The production writer uses the `Send` row for one packet. Both methods
use the same build. The test excludes connection setup, the magicsock
queue, and the external network.

The table gives the median of five runs on Linux amd64, Go 1.27.4,
Tailscale v1.106.5 with P1 to P19 and P25. The host also ran builds.
Each time is the mean time per group in a run.

| Packets | Method | Writes | Time (µs) | Payload (MB/s) | Allocations per group |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1 | Send | 1 | 146 | 8.22 | 26 |
| 1 | SendBatch | 1 | 175 | 6.85 | 25 |
| 12 | Send | 12 | 1,196 | 12.04 | 169 |
| 12 | SendBatch | 1 | 307 | 46.96 | 25 |

For one packet, `SendBatch` took 29 µs more at the median. Times varied
from 118 to 211 µs for Send and 102 to 184 µs for SendBatch. The result
does not show a gain for a single packet. For 12 packets, one write
removed 11 WebSocket messages and 144 allocations per group.

These results do not measure a live relay. For a deployment test, use
an approved pair of peers. Keep the map and path the same for each
build. Record the actual route, drops, reconnects, CPU use, peak RSS,
and median and p95 reply times. Measure payload in both directions
with one stream and with four streams. Check direct UDP separately.

## DERP server round trips (P29)

P29 adds only a test and a benchmark. Repeat them after each upgrade.
Apply the patch queue first. Run from the root of the Tailscale source.

```sh
export CGO_ENABLED=0 GOMAXPROCS=2
go test -tags ts_debug_websockets ./derp/derpserver \
    -run '^TestRelayPatchP29$' -bench '^BenchmarkRelayPatchP29$' \
    -count=5 -benchtime=500x -benchmem
```

Each pair connects two DERP clients to one local DERP server. Each
client uses its own TLS WebSocket and completes the DERP handshake
before timing starts. Each pair sends one group at a time. It changes
direction after each reply. The receiver checks the source, sequence,
packet order and all payload bytes. It sends the eight-byte sequence
number back through the server. The sender checks the reply. The test
fails on a mismatch or connection error. A 30-second limit applies to
each set of connections.

The table gives the median of five runs on a shared Linux amd64 host
with Go 1.27.4 and Tailscale v1.106.5 with P1 through P26 and P29.
Each pair sent 500 groups per run. Each packet held 1,200 bytes.
Throughput includes payload from all pairs and excludes replies.
The p50 and p95 times include the checks and reply for one group.
Each run combines the times from all pairs. One operation for the
allocation count includes one group per pair.

| Pairs | Packets per group | Method | MB/s (range) | p50 (µs) | p95 (µs) | Allocations per operation |
| ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 1 | 1 | Send | 5.25 (3.90–7.23) | 44 | 253 | 52 |
| 1 | 12 | Send | 19.54 (15.80–24.96) | 173 | 3,116 | 253 |
| 1 | 12 | SendBatch | 46.98 (26.74–56.64) | 108 | 256 | 117 |
| 4 | 1 | Send | 10.39 (8.31–14.45) | 109 | 292 | 208 |
| 4 | 12 | Send | 32.86 (29.85–44.53) | 504 | 8,590 | 991 |
| 4 | 12 | SendBatch | 37.73 (32.80–64.87) | 375 | 6,932 | 472 |

For one pair, all five burst runs with SendBatch exceeded the highest
Send throughput. For four pairs, the ranges overlap. CPU time was
shared. The four-pair p95 for SendBatch varied from 3.9 to 8.5 ms.
The single-packet rows use the same Send method as the production
writer. This check excludes magicsock, WireGuard and the public path.
Four pairs use eight connections. They do not model four application
streams on a single DERP connection.
