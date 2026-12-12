# One command over Tailscale SSH (P26)

Use the Linux [userspace client](userspace.md) to connect to a mapped
peer on TCP port 22. The peer must run Tailscale SSH. Its policy must
permit the requested account. This command uses no agent, password,
SSH private key, host route, reverse listener or local forwarding port.

Get the SHA256 fingerprint of the SSH host key from the operator over
a trusted channel. Store that one fingerprint in a file. Protect it and
the file of the remote command from changes by other users. Keep both
outside the session directory. Never put credentials in a command.

For a byte comparison, put the command `cat` in the command file.
Set the peer IP, account, file paths and input file before the run.
Use a private terminal for browser approval.

```sh
tailscaled userspace --profile=standard \
    --ssh-peer="$PEER_IP" --ssh-user="$REMOTE_ACCOUNT" \
    --ssh-pin-file="$HOST_PIN" --ssh-command-file="$COMMAND_FILE" \
    --ssh-timeout=1m < "$INPUT" > "$REPLY" &&
    cmp "$INPUT" "$REPLY"
```

The [relay profile](control.md) changes only the route for control.
It does not change the pinned SSH destination. For a mailbox, use the
approved service command and check its reply with the application.
A byte comparison alone cannot prove mailbox delivery.

* The session sends one exec request after it verifies the host key.
  A change of key stops the connection. Confirm any rotation separately.
* The command file can hold up to 16384 bytes. The remote account shell
  interprets the command. The client copies standard input and output
  as binary streams. It sends remote diagnostics and local status to
  standard error. No PTY is allocated.
* The client reports the most recent active peer path, if known. The
  route can change during the transfer. The report does not measure
  the fraction of traffic on each path.
* The client returns the remote exit status from 0 to 255 and then the
  process ends. A local failure returns 1 without confirmation of a
  remote exit. Check the status report to distinguish these cases.
  After a timeout or a lost connection, verify completion before
  another attempt. The client never repeats the command on reconnect.

Run this test in the patched tree. It checks a host key change, a binary
round trip, separate diagnostics and a remote exit status of 37. It uses
a loopback SSH fixture. It does not test a live tailnet or mailbox.

```sh
CGO_ENABLED=0 go test -tags ts_debug_websockets -count=3 \
    -run '^TestRelayPatchP26' ./cmd/tailscaled
```
