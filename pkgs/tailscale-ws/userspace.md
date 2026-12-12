# One userspace session on Linux

Use the static Linux `tailscaled` of this package. Run the probe first.
It prints the compiled capabilities and exits before a network dial.

```sh
tailscaled userspace --capabilities
tailscaled userspace --help
```

For ordinary Tailscale control with the provider proxy and CA settings,
use this command in a private terminal.

```sh
tailscaled userspace --profile=standard
```

1. Check that the operator permits ordinary Tailscale control, direct
   peer traffic and the DERP regions in the map. If the network needs
   a separate control relay, use the relay profile below instead.
2. Open the approval URL in a private browser. Approve the new node.
3. Check for `registration=confirmed` and `map=fresh` on standard error.
   Use `--require-ephemeral-report` if policy requires an explicit
   ephemeral report from the server.
4. Send SIGINT or SIGTERM to stop. Wait for the cleanup report.

The session uses an in-process LocalAPI, a memory store and the Go
userspace network stack. It needs no TUN, system service, password
database entry, local API socket or TCP control port. It does not
change the host routes. It does not enable an exit node, subnet
advertisement, reverse listener or SSH server. Without an application
command it holds the session for inspection. It does not connect the
stock CLI or other local programs to the tailnet.

## Control route

The relay profile requires an approved authenticated TCP forwarder
for the Tailscale HTTPS control origin. Use
[automatic admission](control.md#automatic-admission) if the approved
relay supports it. For file mode, supply the WSS origin and the
path of the private admission file. Keep credentials out of arguments.
Do not use a DERP endpoint for this purpose.

```sh
tailscaled userspace --profile=relay \
  --control-relay="$CONTROL_RELAY_ORIGIN" \
  --relay-token-file="$ADMISSION_FILE"
```

Each profile selects one control route. The control client keeps TLS
and Noise checks. A permanent failure stops the session. Check policy
and the trust chain before another attempt. The peer path uses the
existing direct and mapped DERP logic. The control relay does not
select a peer relay. Do not use these profiles if the provider forbids
the peer paths. No admission credential ships with the binary.

## Approval and session state

Use a private controlling terminal. For a supervisor, pass the write
end of a private anonymous pipe as descriptor 3 or higher. Add
`--approval-fd=3` for descriptor 3. The pipe check needs procfs.
Keep the pipe separate from standard output and standard error.
Read one line, then close the pipe. Do not record the URL. The
client checks the exact HTTPS login origin before it writes.
It rejects a replacement challenge. The default approval and map
timeout is five minutes. Set `--timeout` to a positive duration up
to ten minutes. A restart always needs new approval. The client
ignores the auth key and OAuth credentials of tsnet.

If the tailnet requires device approval, arrange for an administrator
to check the new entry while this session runs. Browser sign-in and
device approval share the same timeout. The client waits for an
authorized map before it runs a command. A pending device cannot
start the command. Stop the client if you cannot identify the new
entry. Approval of an old entry cannot restore its memory store.

Select a trusted, writable temporary directory with `TMPDIR` if the
default is unavailable. Use the same directory on each launch. A
directory lock permits one session per effective UID in this temporary
directory. A second launch fails before enrollment. The empty lock
directory stays for safe reuse. The client removes its own temporary
session directory on exit. Keep the binary, SSH pins and service
settings outside it.

| Report | Meaning |
| --- | --- |
| `interfaces=unavailable` | No usable interface inventory. The client can try the selected route. |
| `interfaces=loopback-only` | Only loopback is up. The client requires a configured application proxy. |
| `proxy-configured=true` | Proxy selection succeeded. The connection still needs a control exchange. |
| `approval=pending` | The private channel received a challenge. |
| `admin-approval=pending` | The server has the device. An administrator must approve it. |
| `registration=confirmed` | The server supplied an authorized self entry for this node key and a tailnet address. The peer engine can still be starting. |
| `ephemeral=unknown` | The request specified ephemeral mode. The server omitted its report. |
| `ephemeral=confirmed` | The server explicitly reported an ephemeral node. An explicit persistent report stops the session. |
| `map=fresh` | The client accepted the first map on this stream and received a response in the last two minutes. |
| `map=stale` | The stream closed or the last response is too old. The client waits for recovery up to the timeout. |
| `peer=untested service=untested` | No application test ran. Registration alone gives no evidence of message delivery. |
| `logout=acknowledged` | LocalAPI completed the logout request after registration. Check the server separately for deletion. |
| `logout=unconfirmed` | No logout acknowledgment. Check the node in the control service. |

A hard stop can leave a temporary directory and no cleanup report.
The kernel releases the lock. Server expiry depends on server policy.
Do not infer server deletion from local cleanup. Keep the last verified
binary until the replacement passes its probe and a separate live
acceptance test. The session does not install upgrades.

## Trial and timing

Keep the previous release and the replacement in separate directories.
Check the release signature and digests before starting either binary.
Use the absolute path of the verified replacement. Keep the service
settings, SSH keys and current service path unchanged during this test.
Select only an approved route. This example uses the standard profile.

```sh
"$CANDIDATE/bin/tailscaled" userspace --capabilities
"$CANDIDATE/bin/tailscaled" userspace --profile=standard --trial --timings
```

Check for `trial` and `timings` in the capability output. A trial needs
browser approval. It waits for registration and a fresh map, issues no
peer command, logs out and exits. It returns a failure on an unconfirmed
logout or incomplete local cleanup. It rejects a peer command or a
capability probe in the same call. Add `--require-ephemeral-report` if
the server must confirm the ephemeral bit. A trial cannot confirm server
deletion, prove a peer service or change the installed release.

Keep the previous path on failure. Check the pinned peer and the service
in a separate session before changing the service path. To roll back,
stop the new session and select the previous verified path. Each new
ephemeral process requires fresh approval.

`--timings` writes elapsed milliseconds from command entry to standard
error. The events contain no peer or account identifiers. The clock
includes time spent waiting for the operator. The client cannot observe
the instant of a browser click.

| Event | Measurement |
| --- | --- |
| `approval-url` | The private channel accepted the approval URL. |
| `map-fresh` | The client observed a fresh map. A later event can show recovery. |
| `map-stale` | The client detected loss of freshness. |
| `peer-connected` | The TCP connection to the peer opened. SSH authentication still has to complete. |
| `first-stdout` | The client wrote the first nonempty SSH output. Check the application reply separately. |
| `cleanup` | The node closed. Read the logout result separately. |

Subtract the first `map-fresh` time from `first-stdout` for the observed
time from map to output. A silent command has no output event. The
client does not replay a command on a new map.

## Regression test

On the patched Go tree, run this command.

```sh
CGO_ENABLED=0 go test -tags ts_debug_websockets -count=1 \
  -run '^TestRelayPatchP(24|27|28|30|31)' ./cmd/tailscaled ./health
```

The browser fixture uses the local test coordinator and its own
approval origin. It checks the registration follow-up, map, logout
and node removal. It needs no live account. Repeat the test on each
upgrade. Keep the patches until upstream provides the same isolation
and approval checks.

The recovery fixture ends the map stream after the application starts.
It holds the next map until the client reports a stale map. It checks
for one new stream, the same node, one approval and one application call.
A keepalive can refresh the current map only after the client accepts a
map on that stream. The health test checks this rule and the idle limit
with a test clock.

For a 40-second interruption, run the longer check.

```sh
TS_TEST_RECOVERY_40S=1 CGO_ENABLED=0 go test -tags ts_debug_websockets \
  -count=1 -v -run '^TestRelayPatchP27Recovery$' ./cmd/tailscaled
```

The interval starts when the fixture releases the replacement stream.
It ends when the client reports a fresh map. It includes the status
poll interval. This local test gives no live peer or service timing.
