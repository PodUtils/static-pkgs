# archivemount

archivemount-ng 1c, an archive mounted in user space (FUSE), fully static
with musl, for a Linux host (each of `hosts` in `pkg.toml`). It reads
each format of libarchive 3.8.11 (tar, cpio, zip, 7z, iso9660, rar and
the others) with the compression of zlib, bzip2, xz, zstd and lz4, and it
links libfuse 3.18.3; each library is built from its pinned tarball.
Apptainer (`pkgs/apptainer`) runs `archivemount` to mount an archive file
as an image as a user (when it finds no `ratarmount` and no
`fuse-archive`).

The version of upstream is `1c`; `pkg.toml` writes it `1.3`, because a
version of static-pkgs has digits and dots only. `archivemount
--version` reports `1c`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`1.3`, or `1.3.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `archivemount-RELEASE-linux-ARCH.tar.gz` | `./bin/archivemount` |
| `archivemount-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `archivemount-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `archivemount_1c.orig.tar.gz` and
its signature `.asc`, and the tarballs of libfuse, libarchive, zlib,
bzip2, xz, zstd and lz4 (with their signatures, but lz4).

## Use

```sh
archivemount -o ro ARCHIVE MOUNTPOINT
```

A user that is not root mounts with `fusermount3` of the package `fuse3`
(setuid root, in `PATH`). Root, or a process in a user namespace with
`/dev/fuse` (as Apptainer runs it), mounts with no helper. For Apptainer,
unpack the archive into the PREFIX of the archive of Apptainer and put
the link `PREFIX/libexec/apptainer/bin/archivemount ->
../../../bin/archivemount`; a release of Apptainer after `1.6.0` has the
link.

## Features

On: each option of archivemount-ng 1c (`readonly`, `nobackup`,
`nosave`, `subtree=`, `formatraw`, `password` for an encrypted zip
that libarchive reads), each read format of libarchive, the write of a
changed archive on unmount (the formats that libarchive writes). Off in
libarchive: OpenSSL (no AES-encrypted zip and 7z), libxml2 and expat (no
xar), ACLs and extended attributes (archivemount does not give them),
lzo.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `pkgs/fuse3/fuselib.sh`.
It checks the SHA-256 of the tarball of archivemount-ng (the
`.orig.tar.gz` of Debian) and its signature by
`7D69474E84028C5CC0C44163BCFD0B018D2658F1` (наб, the maintainer of
archivemount-ng; the key comes from keys.openpgp.org). The tarball has
the same files as the signed tag `1c` of
git.sr.ht/~nabijaczleweli/archivemount-ng (`pkg.toml` gives the commit);
pkg.py refuses the `~` of that URL in a value. It checks the tarball of
libfuse and its signature of signify by `keys/fuse-3.18.pub` (the key of
`pkgs/fuse3`), and the tarballs and signatures of libarchive and of the
compression libraries (the pins of `pkgs/libarchive`). It builds each
library static, compiles `archivemount.o` with the Makefile of upstream
and links it with `-static` in a second step (the map of GNU ld of the
rule of upstream names a temporary object). It strips the program,
checks that it is static, its version, its libarchive with each
compression library, and its libfuse. It writes `linked.txt` from the
map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, the version of archivemount, libarchive
and libfuse, `--version` in a `scratch` container, and `scripts/pkg.py
linked`. A mount needs `/dev/fuse` and the right to mount, so the check
runs no mount.

## Licence

archivemount-ng is LGPL-2.0-or-later (`archivemount.cpp`); its Makefile
is 0BSD. libarchive is BSD-2-Clause, libfuse3 is LGPL-2.1-only, zlib is
Zlib, libbz2 is bzip2-1.0.6, liblzma is 0BSD, libzstd is BSD-3-Clause OR
GPL-2.0-only and liblz4 is BSD-2-Clause. The source of each is an asset.
The binary also links musl (MIT) and the runtime of GCC and libstdc++:
the GCC Runtime Library Exception 3.1 allows their static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
