# Ephemeral enrollment (P22)

Use this mode for a session that can get a new browser approval after
each daemon start. Keep the service definition, binaries and SSH host
keys on durable storage. Give the service a private socket and a private
directory. Set both paths before you start the service.

```sh
tailscaled --ephemeral --tun=userspace-networking \
    --socket="$PRIVATE_SOCKET" --statedir="$DURABLE_STATE" \
    --no-logs-no-support
```

Run the next commands in a second shell. Use the same socket. Approve
the login in the browser. Add the tags that your policy permits to
`up`, if necessary.

```sh
tailscale --socket="$PRIVATE_SOCKET" up --ssh
tailscale --socket="$PRIVATE_SOCKET" status --json |
    jq '{BackendState, EphemeralRequested, Ephemeral}'
```

## Check the enrollment

- `EphemeralRequested` gives the local mode. It is true even before
  approval. P22 keeps the request on the browser approval follow-up.
- `Ephemeral` gives the last report from the control server in the
  current network map. True means ephemeral. False means persistent.
  A missing report, a cached map or no map gives `null`.
- The upstream v1.106.5 registration response has no confirmation bit.
  P22 reads an optional `Node.Ephemeral` from the server for this node.
  A server can omit it. Check the device in the admin console in that
  case. If automation requires proof, require `Ephemeral == true` and
  `BackendState == "Running"`. A successful login alone gives no proof.

## Restart and removal

The flag selects the memory store. The existing `--state=mem:` also
selects this mode. The daemon rejects a persistent `--state` with
`--ephemeral`. The client has no guarantee that the server can restore
an ephemeral enrollment from disk. P22 does not save the identity for
recovery. A durable `--statedir` keeps local files. Tailscale SSH can
reuse system host keys or its own host keys under `ssh/` there.

Keep the flag in the service definition. A restart loses the machine
identity, the node identity and the preferences in memory. With browser
login the daemon returns to `NeedsLogin`. Run the same `up` command
again and approve the new device. On an active daemon the same command
can reuse the existing login. Do not start a second daemon on that socket.

For a planned stop, allow time for logout. On shutdown the daemon tries
to log out for up to five seconds. A successful logout permits removal
of an ephemeral device. Check removal on the server. A forced stop or
lost connection can leave the record until the server removes inactive
ephemeral devices. The server sets the delay. A new login can overlap
the old record.

A persistent device keeps its old enrollment. P22 ignores its state file
in ephemeral mode. If you replace that device, stop its service first.
Check the new enrollment. Remove the old device separately in the admin
console. A later start without the flag can read the old state file.

## Check a change of upstream version

Run these tests from the patched source tree on Linux amd64 with Go
1.27.4. The integration test uses local daemons and a test control
server. The server models removal on logout. It does not model the
production cleanup delay.

```sh
CGO_ENABLED=0 GOFLAGS=-tags=ts_debug_websockets go test -count=1 \
    -run '^TestRelayPatchP22' ./cmd/tailscaled ./tstest/integration
```
