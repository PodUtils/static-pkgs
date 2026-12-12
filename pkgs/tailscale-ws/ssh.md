# SSH with a UID that has no account (P21)

A static Linux daemon can run with a non-root UID that has no entry
in `/etc/passwd`. Go can get the current account from the UID, GID,
`USER` and `HOME` of the daemon. This is the synthetic account.
The SSH policy must permit the login. P21 adds no account or grant.

## Scope

* One authentication attempt uses one result for each name. Thus the
  `=` rule and the session setup use the same UID. A new login does
  a new lookup. A numeric mapping still uses the UID resolver.
* SSH omits the error message for a missing `getent` or exit 2 only
  if the fallback gives the synthetic account. A timeout, other command
  failure or invalid record still gives a diagnostic.
* Each policy check still tests the mapping and the account. For a
  synthetic name with only `passwd: files` in `/etc/nsswitch.conf`,
  the check reads the account file again. The check uses the initial
  result only if the name and UID are still absent and the daemon
  identity still agrees. A different mapping, a new record, another
  name service or a file error causes a fresh lookup. A directory
  service can thus cause more than one `getent` call.

## Reproduce PodUtils/static-pkgs#57

Run `check-restricted.sh` with the test binaries from the native build.
The script checks that the login test passes. A skip fails this check.
For the SSH test alone, use the patched source and Go from the recipe.
Set `recipe` to the absolute path of `pkgs/tailscale-ws`. Use Docker
on Linux. Do not edit the account files or add helper programs to PATH.

```sh
export CGO_ENABLED=0
go test -count=1 -run '^TestRelayPatchP21' ./util/osuser ./ssh/tailssh
d=$(mktemp -d)
go test -c -o "$d/tailssh.test" ./ssh/tailssh
chmod 755 "$d" "$d/tailssh.test"
image=$(python3 -I "$recipe/../../scripts/pkg.py" get "$recipe" build.image)
docker run --rm --network none --cap-drop ALL --read-only --user 12345:12345 \
    --security-opt no-new-privileges --tmpfs /tmp:rw,nosuid,nodev,mode=1777 \
    -e USER=agent12345 -e HOME=/tmp/home -e SHELL=/bin/sh \
    -v "$d:/fixtures:ro" "$image" /bin/sh -ec '
    mkdir -m 700 "$HOME"
    exec /fixtures/tailssh.test -test.run "^TestRelayPatchP21Login$" -test.v -test.timeout=60s'
```

The first Go test checks the lookup count and the diagnostics. The
login test skips outside its UID fixture. In the container it checks
both a command and a PTY on separate SSH connections. It uses the
in-memory network of upstream, a local policy and a pinned host key.
The monitor and the session child run as separate processes. Each
command must report UID and GID 12345, the synthetic name and the
private home directory. Neither login may log a `getent` error.

The fixture must have supplementary group 12345. A user namespace
with an empty supplementary group list can give an error at child
startup. The child checks the full group list.

On each upstream change, run the tests again. Remove P21 when
upstream handles the miss and checks the synthetic identity without
a duplicate lookup on a host with a local account file only.
