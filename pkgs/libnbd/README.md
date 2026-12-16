# libnbd

The programs of libnbd 1.24.4 (the stable branch 1.24), fully static
with musl, for a Linux host (each of `hosts` in `pkg.toml`): `nbdinfo`,
`nbdcopy`, `nbddump` and `nbdfuse`. They are clients of an NBD server
(for example `qemu-nbd`) and need no `/dev/nbd*` device. They link
libnbd (static), libxml2 2.15.4 (for NBD URIs) and, in `nbdfuse`,
libfuse 3.18.3; each library is built from its pinned tarball.

The package is here for GitHub #42: on a host with no root, no KVM, no
loop and no nbd devices, `qemu-nbd -k SOCKET` serves a disk image (or a
part of it) and `nbdfuse` makes the export a regular file. A tool that
reads a file (for example `ntfscp`) then changes the disk image. podos
may replace `nbdfuse` with `qemu-storage-daemon --export type=fuse` of
its QEMU (PodUtils/podos#47).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`1.24.4`, or `1.24.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `libnbd-RELEASE-linux-ARCH.tar.gz` | `./bin/nbdinfo`, `./bin/nbdcopy`, `./bin/nbddump`, `./bin/nbdfuse` |
| `libnbd-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `libnbd-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `libnbd-1.24.4.tar.gz` and its
signature `.sig`, and the tarballs of libfuse and libxml2.

## Use

```sh
qemu-nbd -k /tmp/nbd.sock -f qcow2 disk.qcow2 &
nbdinfo 'nbd+unix:///?socket=/tmp/nbd.sock'
nbdcopy 'nbd+unix:///?socket=/tmp/nbd.sock' disk.raw
nbddump --length 512 'nbd+unix:///?socket=/tmp/nbd.sock'
mkdir mnt
nbdfuse mnt --unix /tmp/nbd.sock &
# mnt/nbd is a regular file with the bytes of the export.
fusermount3 -u mnt
```

What each program needs at run time:

| Program | Needs |
| --- | --- |
| `nbdinfo` | an NBD server; no root, no device |
| `nbdcopy` | an NBD server; no root, no device |
| `nbddump` | an NBD server; no root, no device |
| `nbdfuse` | an NBD server and `/dev/fuse`; as a user that is not root, `fusermount3` (setuid root, in `PATH`, of the package `fuse3`); root, or a process in a user namespace with `/dev/fuse`, mounts with no helper |

No program is setuid.

## Features

On: NBD URIs (`nbd://`, `nbd+unix://`, `nbd+vsock://`) with libxml2,
the modes `--unix`, `--tcp`, `--vsock`, `--fd` and `[ CMD ARGS ]` (a
server as a subprocess), multi-conn, `nbdcopy` between NBD exports,
files and pipes. Off: TLS (no GnuTLS: `nbds://` URIs fail), `nbdsh`
and the scripts `nbddiscard` and `nbdzero` (they need Python), `nbdublk`
(it needs libublksrv and liburing), the language bindings, the manual
pages (the source tarball has them).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `pkgs/fuse3/fuselib.sh`.
It checks the SHA-256 of the tarball of libnbd and its signature by
`F7774FB1AD074A7E8C8767EA91738F73E1B768A0` (Richard W.M. Jones, the
maintainer of libnbd; the key comes from keyserver.ubuntu.com). It
checks that the tag `v1.24.4` of gitlab.com/nbdkit/libnbd is the commit
of `pkg.toml`, and that each file of the commit is in the tarball with
the same bytes. It checks the tarball of libfuse and its signature of
signify by `keys/fuse-3.18.pub` (the key of `pkgs/fuse3`), and the
SHA-256 of the tarball of libxml2 (GNOME signs no tarball). It builds
libfuse3 and the minimum libxml2 static, then the library of libnbd and
the four programs with `-all-static` of libtool. It strips the
programs, checks that they are static and that each reports the
version of the program and of libnbd. It writes `linked.txt` from the
maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, the version of each program and of its
libnbd, libfuse and libxml2 in `linked.txt`. `nbdserve.py` (python3, the
standard library only) serves a file of 4 MiB on a Unix socket with the
fixed newstyle NBD protocol. `nbdinfo` reads the size of the export,
`nbdcopy` copies the export to a file and a file to the export, and
`nbddump` reads its first bytes; the check compares the bytes. Where
`/dev/fuse` exists and the check runs as root (or `sudo -n` works),
`nbdfuse` mounts the export and the check compares the bytes of
`MOUNTPOINT/nbd`; else it skips the mount and tells why. Then
`nbdinfo --version` in a `scratch` container, and `scripts/pkg.py
linked`.

## Check a mounted export as a user

Run `sh pkgs/libnbd/check.sh --interop LIBNBD_BIN NTFS_BIN`. Give the
two `bin` directories from the libnbd and ntfs-3g releases. Install
`nbdkit` with its file plugin and `fusermount3`. The user needs access
to `/dev/fuse`, not root, a loop device, or a kernel NBD device.

The check uses a private Unix socket and a 64 MiB NTFS disk. It reads
the disk through nbdfuse, writes a file with ntfscp, then unmounts. It
compares the whole export and reads the file from the backing disk.
A read-only export must refuse a write and keep the same digest.
When the host permits a new user namespace, the NTFS mount check also
runs. The workflow checks the published archives on native amd64 and
arm64. It does not build or publish a release.

## Licence

libnbd and its programs are LGPL-2.1-or-later (`COPYING.LIB`). libfuse3
is LGPL-2.1-only and libxml2 is MIT. The source of each is an asset.
The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD): `build.sh`, `check.sh` and
`nbdserve.py`. `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the
common functions of the recipes of T-016.
