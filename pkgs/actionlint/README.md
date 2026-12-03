# actionlint

actionlint 1.7.12, the static checker of GitHub Actions workflow files,
for a Linux host (amd64, arm64). A mirror: upstream publishes a static Go
binary for each host, and this package pins it by SHA-256.

## Assets

| Asset | Contents |
| --- | --- |
| `actionlint-RELEASE-linux-ARCH.tar.gz` | `./bin/actionlint` |
| `actionlint-UNAME_M-Linux-full` | the bare binary |
| `actionlint-RELEASE-linux-ARCH.linked.txt` | the binary, its owner and its source asset |
| `actionlint-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v1.7.12.tar.gz` | the source of upstream at the tag |

## Build

`scripts/mirror.sh` downloads the asset of the host
(`[[mirror.asset]]` of `pkg.toml`), checks its SHA-256 (the values of
`actionlint_1.7.12_checksums.txt` of upstream), checks that the binary is
a static ELF, downloads the source tarball by its SHA-256, and checks that
the tag `v1.7.12` is the commit of `pkg.toml`.

## Check

`scripts/mirror-check.sh`: the member, `check-static.sh`, `1.7.12` in
`actionlint --version`, the same in a scratch container, and
`scripts/pkg.py linked`.

## Licence

actionlint is MIT. The recipe is of this repository (0BSD).
