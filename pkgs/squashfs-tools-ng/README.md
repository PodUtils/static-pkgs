# squashfs-tools-ng

squashfs-tools-ng 1.3.2, the tools of libsquashfs for the SquashFS file
system, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64):
`gensquashfs`, `rdsquashfs`, `sqfs2tar`, `tar2sqfs` and `sqfsdiff`. It
links zlib, xz (liblzma), lz4, zstd, bzip2 and lzo, each built from its
pinned tarball.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.3.2`, or
`1.3.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `squashfs-tools-ng-RELEASE-linux-ARCH.tar.gz` | `./bin/gensquashfs`, `rdsquashfs`, `sqfs2tar`, `tar2sqfs`, `sqfsdiff` |
| `squashfs-tools-ng-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `squashfs-tools-ng-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream and its
signature, the patch `bzip2-stream.patch`, and the source of each
`[[dep]]` of `pkg.toml` (zlib, bzip2, xz, zstd, lz4, lzo).

## Features

On: the compressors of SquashFS gzip, lzma, lzo, lz4, xz and zstd; the
compressors of a tar stream (`sqfs2tar --compressor`, the input of
`tar2sqfs`) gzip, xz, zstd and bzip2; the block compressor with threads.
Off: SELinux labels (`--with-selinux`: no libselinux on the hosts of
PodUtils), the programs of `extras/` (upstream does not install them).

## Patch

`patches/bzip2-stream.patch` fixes two faults of the bzip2 streams of
libio:

* `lib/io/compress/bzip2.c`: at the end of a stream, the loop stops when
  `BZ2_bzCompress` took all the input, before it wrote the end of the
  stream. Now it stops only on `BZ_STREAM_END`.
* `lib/io/uncompress/bzip2.c`: on a truncated stream, the decoder gets no
  more input and loops for ever. Now it stops with an error.

Reproducer: make an image with a file of 300 KB of random data, then
run `sqfs2tar --compressor bzip2 IMG > a.tar.bz2`. With no patch,
`bzip2 -t a.tar.bz2` says that the file ends unexpectedly (it has 256
KiB), and `tar2sqfs OUT < a.tar.bz2` does not stop. With the patch, the
stream is complete and `tar2sqfs` stops with an error on a truncated
stream. Check it again on each upgrade of squashfs-tools-ng.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball and its signature by `13063F723C9E584AEACD5B9BBCE5DC3C741A02D1`
(David Oberhollenzer, the author; the key comes from
keyserver.ubuntu.com, and keys.openpgp.org has no key of this
fingerprint), the tag `v1.3.2` of github.com/AgentD/squashfs-tools-ng at
the commit of `pkg.toml`, and that each file of the commit has the same
bytes in the tarball. It applies the patch, builds each `[[dep]]` from
its checked tarball (the pins and keys of `pkgs/libarchive`; lzo has no
signature, and its SHA-256 is the one of the formula of Homebrew), runs
`configure` with each compressor, and `make` with `-all-static`. It
strips each program, checks that it is static, its version, that
`gensquashfs` and `rdsquashfs` round-trip with each compressor, and the
bzip2 streams of the patch. It writes `linked.txt` from the maps of GNU
ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each program, a round
trip of `gensquashfs` and `rdsquashfs` with each compressor (a file and
a link), `sqfsdiff`, `sqfs2tar` with xz and bzip2 and `tar2sqfs` of its
output, a truncated bzip2 stream, `gensquashfs --version` in a `scratch`
container, and `scripts/pkg.py linked`.

## Licence

The tools are GPL-3.0-or-later and libsquashfs is LGPL-3.0-or-later; some
files are BSD-2-Clause, MIT or of musl (`COPYING.md` of the source).
zlib is Zlib, bzip2 is bzip2-1.0.6, liblzma is 0BSD, zstd is
BSD-3-Clause OR GPL-2.0-only, lz4 is BSD-2-Clause, lzo is
GPL-2.0-or-later. The source of each is an asset. The binaries also link
musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
