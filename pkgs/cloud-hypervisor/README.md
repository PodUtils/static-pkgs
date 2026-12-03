# cloud-hypervisor

Cloud-hypervisor, the virtual machine monitor, 55.0, for a Linux host (amd64, arm64). A mirror:
upstream publishes a static binary for each host, and this package pins
it by SHA-256. cloud-hypervisor-static of the release; ch-remote is not in this package.

## Assets

| Asset | Contents |
| --- | --- |
| `cloud-hypervisor-RELEASE-linux-ARCH.tar.gz` | `./bin/cloud-hypervisor` |
| `cloud-hypervisor-UNAME_M-Linux-full` | the bare binaries |
| `cloud-hypervisor-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `cloud-hypervisor-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v55.0.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v55.0` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`--version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

cloud-hypervisor is Apache-2.0 AND BSD-3-Clause. The recipe is of this repository (0BSD).
