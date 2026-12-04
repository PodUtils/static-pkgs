# tailscale

Tailscale and tailscaled, the client and the daemon of Tailscale, 1.106.3,
for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64). A mirror:
upstream publishes a static binary for each host, and this package pins it
by SHA-256. URL.sha256 of pkgs.tailscale.com gives the SHA-256 of each
asset.

Hosts: the asset `386` of upstream is for i686. The asset `arm` (GOARM=5)
is the one ARM asset of upstream; it is for armv7 and armv6. Upstream
publishes no asset for ppc64le, s390x or loongarch64.

## Assets

| Asset | Contents |
| --- | --- |
| `tailscale-RELEASE-linux-ARCH.tar.gz` | `./bin/tailscale`, `./bin/tailscaled` |
| `tailscale-UNAME_M-Linux-full`, `tailscaled-UNAME_M-Linux-full` | the bare binaries |
| `tailscale-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `tailscale-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v1.106.3.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v1.106.3` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`--version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

tailscale is BSD-3-Clause. The recipe is of this repository (0BSD).
