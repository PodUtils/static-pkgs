# DERP client writes (P25)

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
