# e2fsprogs

e2fsprogs 1.47.4, the tools of the ext2, ext3 and ext4 file systems,
fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `mke2fs`,
`e2fsck`, `tune2fs`, `resize2fs`, `debugfs`, `dumpe2fs`, `e2image`,
`e2undo`, `e2freefrag`, `e4defrag`, `e4crypt`, `filefrag`, `chattr`,
`lsattr`, `badblocks`, `logsave`, `mklost+found`, `fuse2fs` (from the
release `1.47.4.2`), and the second names
`mkfs.ext2`, `mkfs.ext3`, `mkfs.ext4`, `fsck.ext2`, `fsck.ext3`,
`fsck.ext4`, `e2label` and `findfs` (links).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.47.4`, or
`1.47.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `e2fsprogs-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program; a second name is a link |
| `e2fsprogs-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `e2fsprogs-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `e2fsprogs-1.47.4.tar.xz` and its
signature `.tar.sign`, and `fuse-3.18.3.tar.gz` of libfuse.

## Features

On: ext2, ext3 and ext4 with each feature of the release (metadata
checksums, 64bit, inline data, encryption, casefold, fast commit),
journals, `debugfs`, `e2image`, the libblkid and libuuid of e2fsprogs
(no util-linux), `/etc/mke2fs.conf` (built-in defaults when it is
missing), `fuse2fs` with libfuse 3.18.3 (the helper of Apptainer for ext3
images; its option `offset=` reads a file system at an offset in a file).
Off: the translations (NLS), the systemd units and the cron job of
`e2scrub`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball and the signature of the uncompressed tar by
`3AB057B7E78D945C8C5591FBD36F769BC11804F0` (Theodore Ts'o), the tag
`v1.47.4` at the commit of `pkg.toml`, and that each file of the commit
has the same bytes in the tarball. It checks the SHA-256 of the tarball
of libfuse and its signature of signify by `keys/fuse-3.18.pub` (the key
of `pkgs/fuse3`), and builds the static libfuse3 with meson. It runs
`configure --enable-libblkid --enable-libuuid --enable-fuse2fs` with
`-static`, `make` and `make install`. It keeps each ELF program once (a hard link of the
install becomes a symbolic link), strips it, checks that it is static,
the version (also of `fuse2fs` and its libfuse), and makes, checks,
writes and grows an ext4 file system in a file. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: `check-static.sh` of podcrates on each
program, a list of programs, `mke2fs -V`, `mkfs.ext4`, `e2fsck`,
`e2label`, `dumpe2fs`, `debugfs`, `resize2fs` on a file, `fuse2fs
--version`, `mke2fs -V` in a
`scratch` container, and `scripts/pkg.py linked`.

## Licence

e2fsprogs is GPL-2.0-only; its libraries are LGPL-2.0-only (ext2fs,
e2p), BSD-3-Clause (uuid) or MIT-style (ss, et). libfuse3 (in `fuse2fs`)
is LGPL-2.1-only. The tarball of each is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
