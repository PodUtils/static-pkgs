# exfatprogs

exfatprogs 1.4.5, the tools of the exFAT file system of Linux, fully
static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `mkfs.exfat`,
`fsck.exfat`, `tune.exfat`, `exfatlabel`, `dump.exfat`, `exfat2img`,
`lsdosattr` and `chdosattr`. It links libblkid of util-linux 2.42.4,
built from its pinned tarball.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.4.5`, or
`1.4.5.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `exfatprogs-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program above |
| `exfatprogs-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `exfatprogs-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `exfatprogs-1.4.5.tar.xz` of
upstream and its signature, and `util-linux-2.42.4.tar.xz` and its
signature `util-linux-2.42.4.tar.sign`.

The package `fuse-exfat` also has `mkfs.exfat` and `fsck.exfat`. Do not
install both in one `bin` directory.

## Features

On: each program of exfatprogs 1.4.5; libblkid of util-linux (mkfs.exfat
probes the device for an earlier file system); `lsdosattr` and
`chdosattr` with fts of musl-fts (BSD-3-Clause, the static library of
Alpine). Off: the I/O statistics (`--enable-iostats`, off by default
upstream), the test programs, the upcase tables and the script
`exfat-uctbl2bin.sh` (data and a script, not programs of the package).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball and its signature by `D58529CC5376E36D6E1E6F6234F230FAF78E48D3`
(the Exfatprogs Release Signing Key of Hyunchul Lee; the key comes from
keys.openpgp.org), the tag `1.4.5` of github.com/exfatprogs/exfatprogs at
the commit of `pkg.toml`, and that each file of the commit has the same
bytes in the tarball. It checks the tarball of util-linux and its
signature by `B0C64D14301CC6EFAEDF60E4E4B71D5EEC39C284` (Karel Zak; the
key of `pkgs/util-linux`), and builds the static libblkid only. It runs
`configure` (it must find libblkid of util-linux) and `make` with
`-all-static`. It strips each program, checks that it is static and its
version, and runs `mkfs.exfat`, `fsck.exfat` and `exfatlabel` on a file.
It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of each program, `mkfs.exfat`,
`fsck.exfat`, `exfatlabel`, `tune.exfat`, `dump.exfat` and `exfat2img` on
a file, `mkfs.exfat -V` in a `scratch` container, and `scripts/pkg.py
linked`.

## Licence

exfatprogs is GPL-2.0-or-later; libblkid is LGPL-2.1-or-later; musl-fts
is BSD-3-Clause. The source tarballs of exfatprogs and util-linux are
assets. The binaries also link musl (MIT) and the runtime of GCC: the
GCC Runtime Library Exception 3.1 allows its static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
