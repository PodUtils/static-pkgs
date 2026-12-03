# coredns

CoreDNS, the DNS server, 1.15.0, for a Linux host (amd64, arm64). A mirror:
upstream publishes a static binary for each host, and this package pins
it by SHA-256. Each asset has ASSET.sha256 of upstream.

## Assets

| Asset | Contents |
| --- | --- |
| `coredns-RELEASE-linux-ARCH.tar.gz` | `./bin/coredns` |
| `coredns-UNAME_M-Linux-full` | the bare binaries |
| `coredns-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `coredns-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v1.15.0.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v1.15.0` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`-version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

coredns is Apache-2.0. The recipe is of this repository (0BSD).
