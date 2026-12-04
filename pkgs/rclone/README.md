# rclone

Rclone, the sync of files with cloud storage, 1.76.0, for a Linux host
(amd64, arm64, i686, armv7, armv6). A mirror: upstream publishes a static
binary for each host, and this package pins it by SHA-256. SHA256SUMS of
the release (signed by Nick Craig-Wood) gives the SHA-256 of each asset.

Hosts: the asset `linux-386` of upstream is for i686, `linux-arm-v7` for
armv7, and `linux-arm-v6` for armv6. Upstream publishes no asset for
riscv64, ppc64le, s390x or loongarch64.

## Assets

| Asset | Contents |
| --- | --- |
| `rclone-RELEASE-linux-ARCH.tar.gz` | `./bin/rclone` |
| `rclone-UNAME_M-Linux-full` | the bare binaries |
| `rclone-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `rclone-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v1.76.0.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v1.76.0` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

rclone is MIT. The recipe is of this repository (0BSD).
