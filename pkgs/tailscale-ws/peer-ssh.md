# One command over Tailscale SSH (P26 and P28)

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
  The route query has a separate 250 ms limit. A late route report
  cannot replace a confirmed remote exit code with a timeout.

## Local checks

Run these tests in the patched tree. P26 checks a changed host key,
binary streams and rejected destinations. P28 starts two ephemeral
tsnet nodes. It uses a test coordinator, DERP and STUN on loopback.
The coordinator approves both browser requests.

The client sends 1,100,000 bytes to a test SSH service on the mapped
peer at port 22. The service checks the account and command. It sends
the SHA-256 digest of the input on standard output and a diagnostic on
standard error. The test checks the digest, the diagnostic, process
exit status 37 and both logouts.

The service has no shell. This test gives no evidence of live approval,
Tailscale SSH policy or mailbox delivery.

```sh
CGO_ENABLED=0 go test -tags ts_debug_websockets -count=3 \
    -run '^TestRelayPatchP(26|28)' ./cmd/tailscaled ./tsnet
```
