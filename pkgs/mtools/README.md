# mtools

GNU mtools 4.0.50, the tools that read and write an MS-DOS (FAT12,
FAT16, FAT32, VFAT) file system in an image file or on a device with no
mount, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.0.50`, or
`4.0.50.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `mtools-RELEASE-linux-ARCH.tar.gz` | `./bin/mtools` (the multi-call binary), a symbolic link to it for each tool (`mattrib`, `mbadblocks`, `mcat`, `mcd`, `mcopy`, `mdel`, `mdeltree`, `mdir`, `mdoctorfat`, `mdu`, `mformat`, `minfo`, `mlabel`, `mmd`, `mmount`, `mmove`, `mpartition`, `mrd`, `mren`, `mshortname`, `mshowfat`, `mtoolstest`, `mtype`, `mzip`), `./bin/mkmanifest` |
| `mtools-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `mtools-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `mtools-4.0.50.tar.gz`, the release
tarball of GNU, and its signature `mtools-4.0.50.tar.gz.sig`.

## Features

On: each tool of mtools 4.0.50. The binary `mtools` takes its tool from
its name (`argv[0]`), as the links do. Use `-i IMAGE` to work on an image
file (`mcopy -i fd.img file ::/`). The XDF disks of OS/2
(`--enable-xdf`), the code pages of the iconv of musl, and timestamps
after 2038. Each tool reports its version with `--version`;
`mkmanifest` with `-V`.

Off: `floppyd` and `floppyd_installtest` (they need X11), the shell
scripts of mtools (`mxtar`, `uz`, `tgz`, `mcheck`, `mcomp`,
`amuFormat.sh`), the manual pages and the info manual.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`. It
follows the recipe of soarpkgs 55c774a
(`binaries/mtools/static.nixpkgs.stable.yaml`, the static mtools of
nixpkgs): configure and make.

1. It downloads the release tarball of ftp.gnu.org and checks its
   SHA-256 and its signature by the key of Alain Knaff, the maintainer
   (`keys/`, from `gnu-keyring.gpg` of ftp.gnu.org). Upstream has no
   public git tag: `pkg_source_tarball` of `scripts/pkglib2.sh` gets
   this source with no tag (the owner, 2026-12-03).
2. It runs `configure` with `--disable-floppyd` and `make` with
   `-static`. `make install-links` makes the links to `mtools`. GNU ld
   writes the map of each link.
3. It strips the binaries, checks that they are static, the version of
   `mcopy`, and makes, writes and reads a FAT image. It writes
   `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, the links
to `mtools`, `check-static.sh` of podcrates, the version of each tool,
a test on an image file (`mformat`, `minfo`, `mlabel`, `mmd`, `mcopy` in
and out, `mdir`, `mtype`, `mren`, `mattrib`, `mdel`, `mshowfat`,
`mdeltree`), `mcopy --version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

GNU mtools is GPL-3.0-or-later (`COPYING` of the source). The release
tarball and its signature are source assets. The binaries also link
musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD).
