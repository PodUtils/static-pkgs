# incus

Incus, the client of Incus, 7.7.0, for a Linux host (amd64, arm64). A
mirror: upstream publishes a static binary for each host, and this package
pins it by SHA-256. checksums.txt of the release gives the SHA-256 of each
asset. incus --version prints 7.7.

Hosts: upstream publishes the Linux client for x86_64 and aarch64 only. It
publishes no asset for the other hosts of this repository.

## Assets

| Asset | Contents |
| --- | --- |
| `incus-RELEASE-linux-ARCH.tar.gz` | `./bin/incus` |
| `incus-UNAME_M-Linux-full` | the bare binaries |
| `incus-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `incus-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v7.7.0.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v7.7.0` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`--version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

incus is Apache-2.0. The recipe is of this repository (0BSD).
