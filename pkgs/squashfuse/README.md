# squashfuse

squashfuse 0.6.5, a squashfs image mounted in user space (FUSE), fully
static with musl, for a Linux host (each of `hosts` in `pkg.toml`):
`squashfuse` (the high-level program) and `squashfuse_ll` (the low-level
program, with more than one thread). It links libfuse 3.18.3 and the
decompressors zlib, xz, LZO, LZ4 and zstd, each built from its pinned
tarball. Apptainer (`pkgs/apptainer`) runs `squashfuse_ll` to mount a SIF
image as a user that is not root.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`0.6.5`, or `0.6.5.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `squashfuse-RELEASE-linux-ARCH.tar.gz` | `./bin/squashfuse`, `./bin/squashfuse_ll` |
| `squashfuse-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `squashfuse-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `squashfuse-0.6.5.tar.gz`, and the
tarballs of libfuse, zlib, xz, lzo, lz4 and zstd (with their signatures,
but lzo and lz4).

## Use

```sh
squashfuse_ll -o offset=N IMAGE MOUNTPOINT
```

A user that is not root mounts with `fusermount3` of the package `fuse3`
(setuid root, in `PATH`). In a user namespace with `/dev/fuse` (as
Apptainer runs it), squashfuse mounts with no helper. For Apptainer,
unpack the archive into the PREFIX of the archive of Apptainer: the link
`libexec/apptainer/bin/squashfuse_ll` of Apptainer then finds
`bin/squashfuse_ll`.

## Features

On: squashfs images with each compressor (gzip, xz, LZO, LZ4, zstd),
extended attributes, the options `offset=`, `subdir=`, `notify_pipe=`,
and for `squashfuse_ll` `timeout=`, `uid=`, `gid=` and more than one
thread. Off: the demo programs (`squashfuse_ls`, `squashfuse_extract`),
the shared library `libsquashfuse`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `pkgs/fuse3/fuselib.sh`.
It checks the SHA-256 of the tarball of squashfuse, the tag `0.6.5` of
github.com/vasi/squashfuse at the commit of `pkg.toml`, and that each
file of the commit has the same bytes in the tarball. It checks the
tarball of libfuse and its signature of signify by `keys/fuse-3.18.pub`
(the key of `pkgs/fuse3`), and the tarballs and signatures of the
decompressors (the pins of `pkgs/squashfs-tools`). It builds each
library static, runs `configure` (each decompressor and libfuse 3 must
be found) and `make` with `-all-static`. It strips the programs, checks
that they are static, their version, and the option `uid` of
`squashfuse_ll`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, the version of each program, libfuse 3
(`libfuse3.a` in `linked.txt`, the option `max_threads` of
`squashfuse_ll`), the options `uid` and `gid` of `squashfuse_ll`,
`squashfuse --help` in a `scratch` container, and `scripts/pkg.py linked`. A mount
needs `/dev/fuse` and the right to mount, so the check runs no mount.

## Licence

squashfuse is BSD-2-Clause. libfuse3 is LGPL-2.1-only, liblzo2 is
GPL-2.0-or-later, zlib is Zlib, liblzma is 0BSD, liblz4 is BSD-2-Clause
and libzstd is BSD-3-Clause OR GPL-2.0-only. The source of each is an
asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
