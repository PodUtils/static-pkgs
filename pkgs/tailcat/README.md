# tailcat

Tailcat, netcat over the data plane of Tailscale, 0.8.0, for a Linux host
(amd64, arm64, armv7). A mirror: upstream publishes a static binary for
each host, and this package pins it by SHA-256. checksums.txt of the
release gives the SHA-256 of each asset.

Hosts: the asset `linux_armv7` of upstream is for armv7. Upstream
publishes no asset for the other hosts of this repository.

## Assets

| Asset | Contents |
| --- | --- |
| `tailcat-RELEASE-linux-ARCH.tar.gz` | `./bin/tailcat` |
| `tailcat-UNAME_M-Linux-full` | the bare binaries |
| `tailcat-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `tailcat-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v0.8.0.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v0.8.0` is the commit of
`pkg.toml` and has a good SSH signature of the tagger Brad Fitzpatrick
(`git verify-tag` with `keys/allowed_signers`). `scripts/mirror-check.sh` runs each binary with
`--version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

tailcat is BSD-3-Clause. The recipe is of this repository (0BSD).
