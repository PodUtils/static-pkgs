# earlyoom

earlyoom 1.9.0, the early out-of-memory daemon, fully static with musl,
for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.9.0`, or
`1.9.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `earlyoom-RELEASE-linux-ARCH.tar.gz` | `./bin/earlyoom` |
| `earlyoom-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `earlyoom-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each option of earlyoom (`-m`, `-s`, `-M`, `-S`, `--prefer`,
`--avoid`, `--ignore`, `-g`, `-n` with `notify-send` of the host,
`-N` scripts). Off: the manual page (pandoc), the systemd unit.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `v1.9.0` of github.com/rfjakob/earlyoom and checks that it is the commit of `pkg.toml`; upstream publishes no tarball, and the source asset is the git archive of the commit. It runs `make earlyoom` with `-static`, strips `earlyoom`, checks that it is static and its version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, the version of `-h`, a report of the memory of the host, `earlyoom -h` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

earlyoom is MIT; the git archive of its commit is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
