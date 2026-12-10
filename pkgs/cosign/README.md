# cosign

Cosign, the signer and verifier of Sigstore, 3.1.6, for a Linux host
(amd64, arm64, armv7, riscv64, ppc64le, s390x). A mirror: upstream
publishes a static binary for each host, and this package pins it by
SHA-256. Each asset has a Sigstore bundle of upstream
(ASSET.sigstore.json).

Hosts: the asset `cosign-linux-arm` of upstream (GOARM=7) is for armv7.
Upstream publishes no asset for i686, armv6 or loongarch64.

## Assets

| Asset | Contents |
| --- | --- |
| `cosign-RELEASE-linux-ARCH.tar.gz` | `./bin/cosign` |
| `cosign-UNAME_M-Linux-full` | the bare binaries |
| `cosign-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `cosign-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `v3.1.6.tar.gz` | the source of upstream at the tag |

## Build and check

`scripts/mirror.sh` downloads the asset of the host, checks its SHA-256,
checks that each binary is a static ELF, downloads the source tarball by
its SHA-256, and checks that the tag `v3.1.6` is the commit of
`pkg.toml` and has a good SSH signature of the tagger Zach Steindler
(`git verify-tag` with `keys/allowed_signers`). `scripts/mirror-check.sh` runs each binary with
`version` on the host and in a scratch container, and runs
`scripts/pkg.py linked`.

## Licence

cosign is Apache-2.0. The recipe is of this repository (0BSD).
