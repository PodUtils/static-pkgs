# dateutils

dateutils 0.4.12, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `dateadd`, `dateconv`, `datediff`, `dategrep`, `dateround`,
`dateseq`, `datesort`, `datetest`, `datezone`, `strptime`, and the short
links `dadd`, `dconv`, `ddiff`, `dgrep`, `dround`, `dseq`, `dsort`,
`dtest` and `dzone`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.4.12`, or
`0.4.12.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `dateutils-RELEASE-linux-ARCH.tar.gz` | `./bin/dateadd`, `./bin/dateconv`, `./bin/datediff`, `./bin/dategrep`, `./bin/dateround`, `./bin/dateseq`, `./bin/datesort`, `./bin/datetest`, `./bin/datezone`, `./bin/strptime`, `./bin/dadd`, `./bin/dconv`, `./bin/ddiff`, `./bin/dgrep`, `./bin/dround`, `./bin/dseq`, `./bin/dsort`, `./bin/dtest`, `./bin/dzone` |
| `dateutils-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `dateutils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each tool, leap seconds, the time zones of the host
(`/usr/share/zoneinfo`; `--from-zone`, `--zone`), the formats of input
and output.
Off: the download of the tzmap files at build time (`--disable-tzmap-fetch`:
the build has no network for it; give a tzmap file with `--from-zone`
when needed).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `6CB0D61E23A4275CC2CFA16194C9A1AC82C9390E` (Sebastian Freundt, the author; a DSA key; the key comes from keyserver.ubuntu.com; the signature signs the uncompressed tar), the tag `v0.4.12` of github.com/hroptatyr/dateutils at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `configure` and `make` with `-all-static`, strips each tool, checks that it is static, the version and `dateadd`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each tool, a run of each tool, `dateadd --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

dateutils is BSD-3-Clause. Its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
