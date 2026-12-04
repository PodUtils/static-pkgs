# vnstat

vnStat 2.14, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`vnstat` and the daemon `vnstatd`. They link SQLite 3.54.1, built from
the pinned source of pkgs/sqlite.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.14`, or
`2.14.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `vnstat-RELEASE-linux-ARCH.tar.gz` | `./bin/vnstat`, `./bin/vnstatd` |
| `vnstat-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `vnstat-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (sqlite).

## Features

On: the daemon and the database (SQLite), each output (summary, hours,
days, months, years, top days, five minutes, live traffic, JSON, XML),
the configuration file (`/etc/vnstat.conf` or `--config`).
Off: `vnstati` (the image output needs libgd with libpng and FreeType).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `23EF1DD76E65248FB055201ADAFE84E63D140114` (Teemu Toivola, the author; the key comes from keys.openpgp.org), the tag `v2.14` of github.com/vergoh/vnstat at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball (but `examples/init.d/centos` and `ubuntu`: links in git, directories in the tarball). It builds the amalgamation of SQLite as a static library, runs `configure --disable-image-output` and `make` with `-static`, strips each program, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, a new database of `vnstatd`, `vnstat --add`, `--json` and `--iflist`, `vnstat --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

vnStat is GPL-2.0-only; SQLite is in the public domain. Their sources are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
