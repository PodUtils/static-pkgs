# Control transport (P23)

Select one approved control route for the Linux userspace command.
The standard profile uses HTTPS to the Tailscale coordinator.
The relay profile requires approval for the forwarder, the protocol
and the coordinator on port 443. Check the provider policy first.
Stop if the provider or coordinator denies access.

```sh
tailscaled userspace --profile=standard
```

For an approved relay profile, set `RELAY_ORIGIN` to the WSS origin.
Set `ADMISSION_FILE` to the path of the private forward token file.
Use a regular file in a private directory. Set mode 0600.
Use one line of visible ASCII without spaces. The limit is 8192 bytes
with the line ending. Do not put the token in the URL or command.

```sh
tailscaled userspace --profile=relay --control-relay="$RELAY_ORIGIN" \
    --relay-token-file="$ADMISSION_FILE"
```

## Scope

* P23 adds an optional policy to each tsnet server. The stock daemon
  and a server without this policy keep the upstream dialer.
* The relay must support the [forward protocol](https://tcp.ssh.relay.ajam.dev/llms.txt).
  It receives `X-Relay-Token` on a WSS request for
  `/connect/controlplane.tailscale.com/443`. The client reads the file
  for each new connection. Replace it atomically before expiry.
  The operator supplies and renews the token.
* The WebSocket carries binary TCP data. Control uses the coordinator
  certificate for `/key` and `/ts2021`. Noise authenticates the server
  with the key from `/key`. The forwarder has a separate TLS connection.
  No local proxy, reverse service, helper process or DERP route is
  necessary for this transport.
* The client keeps the provider environment. For HTTPS and WSS it uses
  the first nonempty value of `HTTPS_PROXY`, `https_proxy`, `ALL_PROXY`
  and `all_proxy`. Set only the values that the provider approves.
  `NO_PROXY` precedes `no_proxy`. Neither `HTTP_PROXY` nor `http_proxy`
  applies to HTTPS. System trust includes the Linux CA settings
  `SSL_CERT_FILE` and `SSL_CERT_DIR`. The client changes no variables.
* A forward handshake has a 15-second limit. The key request has a
  30-second limit. The upstream Noise deadline is at most 60 seconds.
  The userspace startup timeout can stop the operation earlier.
  The control client retries transient faults on the same route.
  It does not select a second route, a plaintext port or a redirect.
* A control Noise upgrade rejection applies to login. Check the
  coordinator and provider policy. For a relay denial, check forward
  admission. For a certificate error, check the origin and CA settings.
  Start a new session only after correction. Check DERP separately.

## Browser confirmation (P32)

An HTTP 410 response to a browser follow-up can contain the exact
message `auth path not found`. It gives no proof of approval. For an
unsigned ephemeral browser request with no auth key or key rotation,
the client can ask the coordinator once about the same node. It omits
the spent URL. It keeps the same Noise client, route and node key.
The check has a limit of 15 seconds within the session timeout.

A second challenge, an error, a key change or an incomplete login
stops the session. HTTP 403 and other HTTP 410 messages stay terminal.
The client requires a fresh authorized map for its own node before
it runs a command. See [device approval](userspace.md#approval-and-session-state).

## Recheck on an upstream change

Apply the package patches. In the patched source tree, run

```sh
CGO_ENABLED=0 go test -tags ts_debug_websockets -count=1 \
    -run '^TestRelayPatchP(23|32)' ./net/controlrelay ./control/controlclient
```

The Linux fixture uses a loopback HTTPS proxy. A direct control endpoint
allows the key request and rejects the Noise upgrade with HTTP 403.
A separate profile tests the authenticated WSS forwarder. The test
checks registration and a map with the upstream test coordinator.
It repeats the map request on a new connection. It checks a bad CA,
a wrong Noise key, a redirect and a revoked token. It counts proxy
requests to detect a retry after denial. This test gives no result
for public enrollment, peer traffic or provider acceptance.

The P23 fixture also checks the P32 follow-up. It checks a pending
device, an approved device, a second challenge, malformed replies,
denials and an expired node key. It counts the registration requests
and checks the identity and ephemeral flag on each request.
