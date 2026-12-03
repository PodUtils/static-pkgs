# shellcheck

ShellCheck 0.12.0, the static analysis tool for shell scripts, for a
Linux host (amd64, arm64, armv6, riscv64). A mirror: upstream publishes a
static binary for each host (built with GHC on Alpine), and this package
pins it by SHA-256.

## Assets

| Asset | Contents |
| --- | --- |
| `shellcheck-RELEASE-linux-ARCH.tar.gz` | `./bin/shellcheck` |
| `shellcheck-UNAME_M-Linux-full` | the bare binary |
| `shellcheck-RELEASE-linux-ARCH.linked.txt` | the binary, its owner and its source asset |
| `shellcheck-RELEASE-linux-ARCH.components.txt` | the asset of upstream and its SHA-256 |
| `ShellCheck-0.12.0.tar.gz` | the source of upstream: the tarball of Hackage (`cabal sdist`) |

The assets of upstream: `shellcheck-v0.12.0.linux.x86_64.tar.xz` (amd64),
`linux.aarch64` (arm64), `linux.armv6hf` (armv6) and `linux.riscv64`
(riscv64).

## Build

`scripts/mirror.sh` downloads the asset of the host
(`[[mirror.asset]]` of `pkg.toml`), checks its SHA-256 (the digest of the
asset of the GitHub release; upstream signs no file), checks that the
binary is a static ELF, downloads the source tarball of Hackage by its
SHA-256, and checks that the tag `v0.12.0` is the commit of `pkg.toml`.

## Check

`scripts/mirror-check.sh`: the member, `check-static.sh`, `0.12.0` in
`shellcheck --version` (`version: 0.12.0`), the same in a scratch
container, and `scripts/pkg.py linked`.

## Licence

ShellCheck is GPL-3.0-or-later; the tarball of Hackage is a source
asset. The binary of upstream holds the Haskell packages of Hackage (BSD,
MIT or ISC), the runtime of GHC (BSD-3-Clause), musl (MIT) and GMP of
Alpine (LGPL-3.0-or-later OR GPL-2.0-or-later). The owner accepts the
licences of the binaries of upstream (2026-12-03). The recipe is of this
repository (0BSD).
