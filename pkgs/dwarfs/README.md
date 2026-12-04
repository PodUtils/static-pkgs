# dwarfs

DwarFS 0.15.10, the deduplicating compressed read-only file system: the
static multi-call binary `dwarfs-universal` of upstream, for a Linux
host (each of `hosts` in `pkg.toml`). A
mirror: the recipe pins the binaries of the release of upstream by
SHA-256 and checks them (`scripts/mirror.sh`).

## Assets

For each host ARCH and release RELEASE (`0.15.10`, or `0.15.10.N` for a
rebuild):

| Asset | Member or contents |
| --- | --- |
| `dwarfs-RELEASE-linux-ARCH.tar.gz` | `./bin/dwarfs` (the multi-call binary), `./bin/mkdwarfs`, `./bin/dwarfsck`, `./bin/dwarfsextract` (symbolic links to `dwarfs`) |
| `dwarfs-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `dwarfs-RELEASE-linux-ARCH.components.txt` | the asset of upstream and the source tarball, with their SHA-256 |

The source, one copy for all hosts: `dwarfs-0.15.10.tar.xz`, the source
tarball of the release of upstream (with the submodules).

## Features

The binary of upstream takes its tool from its name (`argv[0]`), or
from `--tool=NAME`:

* `dwarfs`: the FUSE driver. It mounts an image (`dwarfs IMAGE DIR`). It
  needs `/dev/fuse` and `fusermount3` of the host.
* `mkdwarfs`: makes an image of a tree.
* `dwarfsck`: checks an image and lists its files.
* `dwarfsextract`: extracts the files of an image, or writes them as an
  archive (libarchive).

Each tool reports its version in the first lines of `--help`. The
binary has jemalloc, FLAC, brotli, lz4, xz, zstd and the other libraries
of upstream (`dwarfs --help` lists them).

Hosts: the asset `Linux-arm` of upstream is for armv6 with hard float
(`.docker/toolchain-install.sh` of the source); the hosts `armv6` and
`armv7` use it. The asset `Linux-i386` is for the host `i686`. The
asset `Linux-loongarch64` is for the host `loongarch64`. Upstream also
ships ppc64 (big-endian): the hosts of this repository do not have it.

## Build

`build.sh` runs `scripts/mirror.sh` in `alpine:3.24.4` (pinned by digest
in `pkg.toml`), as the recipe of soarpkgs 55c774a
(`binaries/dwarfs/static.multicall.stable.yaml`) uses the universal
binary. `mirror.multicall` of `pkg.toml`: the first binary is the file
of the asset, and each other binary is a symbolic link to it.

1. It downloads the asset of the host and checks its SHA-256 (from the
   GitHub API and the SHA-256 list of the release notes). Upstream signs
   no file.
2. It checks that the binary is a static ELF, and writes the archive.
3. It downloads the source tarball, checks its SHA-256, and checks that
   the tag `v0.15.10` is the commit of `pkg.toml`.

`check.sh` runs `scripts/mirror-check.sh`: the members of the archive,
the links to `dwarfs`, `check-static.sh` of podcrates, the version of
each tool (`--help`), the same in a `scratch` container, and
`scripts/pkg.py linked`. Then `mkdwarfs` makes an image of a small tree,
`dwarfsck` checks it, and `dwarfsextract` gives back the same tree.

## Licence

DwarFS is GPL-3.0-or-later (the tools, `dwarfs_writer` and
`dwarfs_rewrite`) and MIT (the libraries that read an image), as
`LICENSE` of the source states. The binary of upstream also links its
libraries with their licences. The source tarball is the source asset.

The recipe is of this repository (0BSD).
