# gvx

`rungvx` of gvx 0.37.10002026120700 (gfire-sigs/gvx: gVisor with the
systrap platform behind a CLI that runs as a user that is not root), with
five patches of open upstream issues, fully static (Go 1.27.4 with
`CGO_ENABLED=0`), for a Linux host (each of `hosts` in `pkg.toml`:
amd64 and arm64). GitHub #33 asks for it: podvm runs a guest with gVisor
on hosts with no KVM (podvm#793). This package has only the patched
program; it has no build of `rungvx` with no patch (upstream publishes
one for each host).

## Patches

Each patch is the diff of the body of its upstream issue, in
`patches/`. Each file has a header: the issue, the reason and a
reproducer. The build applies them in this order and stops when a patch
does not apply. Remove a patch when its issue closes and the pinned tag
has the fix.

| Patch | Upstream issue | Change |
| --- | --- | --- |
| `gvx-472-tun-vnet-hdr.patch` | gfire-sigs/gvx#472 | TUN accepts `IFF_VNET_HDR`, `TUNSETOFFLOAD` with TSO, and completes a partial checksum in the device: wireguard-go and tailscaled get a real TUN |
| `gvx-473-inotify-short-read.patch` | gfire-sigs/gvx#473 | `read(2)` of inotify with a short buffer and no event blocks or gives `EAGAIN`, as Linux does (standalone wireguard-go) |
| `gvx-474-netlink-rule-groups.patch` | gfire-sigs/gvx#474 | netlink accepts the multicast groups of the routing rules (the monitor of tailscaled does not poll) |
| `gvx-475-dev-console.patch` | gfire-sigs/gvx#475 | `/dev/console` (5:1) on the output of the sandbox (systemd as PID 1 prints its boot) |
| `gvx-478-link-socket.patch` | gfire-sigs/gvx#478 | `rungvx run --link-socket PATH`: the link network mode of the SDK from the CLI |

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`0.37.10002026120700`, or `0.37.10002026120700.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `gvx-RELEASE-linux-ARCH.tar.gz` | `./bin/rungvx` |
| `gvx-RELEASE-linux-ARCH.linked.txt` | each Go module of the link (`go version -m`), its owner and its source asset |
| `gvx-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `v0.37.10002026120700.tar.gz` (the
archive of GitHub of the tag), the five patches,
`gvx-0.37.10002026120700-vendor.tar.xz` (`vendor/` of `go mod vendor`:
the source of each Go module of the build) and `go1.27.4.src.tar.gz`
(the Go toolchain).

## Use

```sh
rungvx run --rm alpine:latest true
rungvx run --rm --link-socket /run/user/1000/link.sock alpine:latest ip addr
rungvx version
```

`rungvx version` gives `rungvx v0.37.10002026120700+dirty` and the line
`commit 199c1285c813679e518b63d1d04bc34005f02e89 (...) modified`: the tag,
its commit, and the patches. systrap needs `ptrace` and signals between
the processes of the sandbox; it needs no user namespace and no KVM. An
AppArmor profile or `kernel.yama.ptrace_scope` 2 or 3 can refuse it;
`rungvx` then gives the cause.

## Hosts

gVisor has the architectures amd64 and arm64 only (`pkg/sentry/arch`,
the systrap and KVM platforms); the release of upstream also has these
two Linux hosts. No other host of static-pkgs builds gvx: a build for
riscv64, i686, ppc64le or s390x stops at `pkg/sentry/hostcpu` ("missing
function body"). The Go of
the build uses its defaults: `GOAMD64=v1` and `GOARM64=v8.0` (upstream
gives `GOAMD64=v2`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`:

1. It checks the SHA-256 of the tarball, that the tag is the commit of
   `pkg.toml`, the SSH signature of the tag (`git verify-tag` with
   `keys/allowed_signers`, the key of the tagger lemon-mint), and that
   each file of the commit has the same bytes in the tarball.
2. It builds Go 1.27.4 from `go1.27.4.src.tar.gz` (SHA-256 of `pkg.toml`)
   with `make.bash` and the Go of Alpine (1.26.12) as the bootstrap. The
   dep cache keeps the toolchain. `GOTOOLCHAIN=local`: Go downloads no
   toolchain.
3. It puts the `.git` of the tag into the tree of the tarball, checks
   that the tree is a clean checkout of the commit, and applies the
   patches (`git apply`). `go build -buildvcs=true` then records the tag,
   the commit and the change.
4. `go mod download` checks each module against `go.sum` and the
   checksum database; `go mod verify` checks the module cache;
   `go mod vendor` writes `vendor/` (the source asset). The build is
   offline: `GOPROXY=off`, `-mod=vendor`, `CGO_ENABLED=0`, `-trimpath`.
5. It checks that `rungvx` is static, its version lines, and that
   `rungvx run` has `--link-socket`. It writes `linked.txt` from
   `go version -m`: each module must be in `vendor/modules.txt`.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `--version` and the commit, a sandbox of
an OCI image archive (one layer with the `rungvx` of the archive, no
registry, `--network none`) run as the user of the check, a second
sandbox with `--link-socket` on a Unix socket of a test, `rungvx
--version` in a `scratch` container, and `scripts/pkg.py linked`. A
sandbox skips under qemu-user (no `ptrace`), or on the exact hint of
`rungvx` for an AppArmor profile or `kernel.yama.ptrace_scope` that
refuses systrap.

## Licence

gvx is Apache-2.0 (`LICENSE` of the source; a fork of gVisor,
Apache-2.0). The patches are of the upstream issues, under the licence
of gvx. The Go modules of the link are Apache-2.0, BSD-3-Clause and MIT
(`rungvx license -list`); the Go standard library and the toolchain are
BSD-3-Clause.

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
