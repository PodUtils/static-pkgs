# fuse-exfat

exfat 1.4.0 (the Free exFAT implementation), fully static with musl, for
a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): the file system in user space
`mount.exfat-fuse` (FUSE 2, with libfuse 2.9.9) and the tools of
exfat-utils: `mkexfatfs`, `exfatfsck`, `dumpexfat`, `exfatlabel`,
`exfatattrib`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.4.0`, or
`1.4.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `fuse-exfat-RELEASE-linux-ARCH.tar.gz` | `./bin/mount.exfat-fuse`, `mkexfatfs`, `exfatfsck`, `dumpexfat`, `exfatlabel`, `exfatattrib`, and the links `mount.exfat`, `mkfs.exfat`, `fsck.exfat` (as the install of upstream) |
| `fuse-exfat-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `fuse-exfat-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `fuse-exfat-1.4.0.tar.xz` (the git
archive of the commit of the tag `v1.4.0`), the patch
`mount-order.patch`, and `fuse-2.9.9.tar.gz` of libfuse with its
signature. The tarballs of the release of upstream hold one half of the
tree each (`fuse-exfat`, `exfat-utils`); the git archive holds all.

The package `exfatprogs` also has `mkfs.exfat` and `fsck.exfat`. Do not
install both in one `bin` directory.

## Use

A user that is not root mounts with `fusermount` of the package `fuse`
(setuid root, in `/usr/bin` or in `PATH`). `mount -t exfat` runs
`mount.exfat` (put it in `/sbin` or `/usr/sbin`).

## Features

On: each program of exfat 1.4.0, the order of the arguments of mount(8)
(the patch). Off: libublio (for FreeBSD only). This package links
libfuse 2 and pairs with the package `fuse`: the build gives configure
`fuse.pc` only (configure takes FUSE 3 when it finds `fuse3.pc`).

## Patch

`patches/mount-order.patch`: mount(8) runs `mount.exfat SPEC DIR -o
OPTIONS`. getopt of musl stops at the first operand, so
`mount.exfat-fuse` of upstream sees no options and gives its usage. The
patch takes the two operands before and after the options. It is the
patch of Alpine `0001-allow-command-line-argument-order-used-by-mount-8.patch`
(Kaarle Ritvanen, 2018), made again for the source of 1.4.0. Reproducer:
`mount.exfat-fuse /no-such-file /mnt -o ro` gives the usage with no
patch, and `failed to open` with the patch. Check it again on each
upgrade of exfat.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `pkgs/fuse/fuse2lib.sh`.
It checks the tag `v1.4.0` of github.com/relan/exfat at the commit of
`pkg.toml` (a light tag: upstream signs no tag and no tarball), and
writes the git archive of the commit. It applies the patch. It checks the
SHA-256 of the tarball of libfuse 2.9.9 and its signature by
`ED31791B2C5C1613AF388B8AD113FCAC3C4E599F` (Nikolaus Rath; the key of
`pkgs/fuse`), and builds the static libfuse. Then it runs `autoreconf`,
`configure` and `make` with `-static`. It strips each program, checks
that it is static, the version of each program, and `mkfs.exfat`,
`fsck.exfat` and `exfatlabel` on a file. It writes `linked.txt` from the
maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of each program, `mkfs.exfat`,
`fsck.exfat`, `exfatlabel` and `dumpexfat` on a file, the order of
mount(8) on a missing file, `mkexfatfs -V` in a `scratch` container, and
`scripts/pkg.py linked`. A mount needs `/dev/fuse` and the right to
mount, so the check runs no mount.

## Licence

exfat is GPL-2.0-or-later; libfuse 2 is LGPL-2.1-only. The source of each
is an asset. The binaries also link musl (MIT) and the runtime of GCC:
the GCC Runtime Library Exception 3.1 allows its static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
