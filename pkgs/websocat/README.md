# websocat

Websocat, netcat for WebSocket (the build websocat_max: each feature), 1.14.2, for a Linux host (amd64, arm64). A mirror:
upstream publishes a static binary for each host, and this package pins
it by SHA-256. websocat_max is the build of upstream with each feature.

## Assets

| Asset | Contents |
| --- | --- |
| `websocat-RELEASE-linux-ARCH.tar.gz` | `./bin/websocat` |
| `websocat-UNAME_M-Linux-full` | the bare binaries |
| `websocat-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `websocat-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v1.14.2.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v1.14.2` is the commit of
`pkg.toml`. `scripts/mirror-check.sh` runs each binary with
`--version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

websocat is MIT. The recipe is of this repository (0BSD).
