# fuse

The helpers of libfuse 2.9.9 (FUSE 2), fully static with musl, for a
Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `fusermount`, `mount.fuse` and
`ulockmgr_server`. 2.9.9 is the last release of libfuse 2. The helpers
of libfuse 3 are in the package `fuse3`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.9.9`, or
`2.9.9.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `fuse-RELEASE-linux-ARCH.tar.gz` | `./bin/fusermount`, `./bin/mount.fuse`, `./bin/ulockmgr_server` |
| `fuse-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `fuse-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `fuse-2.9.9.tar.gz` of upstream, its
signature `fuse-2.9.9.tar.gz.asc`, and the patch
`version-options.patch`.

## Install

`fusermount` mounts for a user that is not root only when it is setuid
root. The archive holds it as a normal file with mode 0755. To let users
mount, install it as root:

```sh
install -o root -g root -m 4755 bin/fusermount /usr/bin/fusermount
```

A program that links libfuse 2 runs `/usr/bin/fusermount`, else
`fusermount` of `PATH`. `fusermount` reads `/etc/fuse.conf` when it
exists.

## Features

On: each option of `fusermount` (`-u`, `-z`, `-q`, `-o`) and of
`mount.fuse` (`setuid=`, the types `mount.fuse TYPE#SOURCE`), and
`ulockmgr_server` (a file system that links libulockmgr runs it for the
POSIX locks). Off: the update of `/etc/mtab` (`--disable-mtab`: the kernel
gives the mounts in `/proc/self/mounts`), the examples, the udev rule and
the init script (the archive has the programs only).

## Patch

`patches/version-options.patch`: `mount.fuse -V` and `ulockmgr_server
-V` (or `--version`) print `NAME version: VERSION`. Upstream, these two
programs have no option for their version, and each binary of a release
reports its version (`AGENTS.md`). Reproducer: `mount.fuse -V` of
upstream prints its usage and exits 1; `ulockmgr_server -V` prints
`Invalid argument` and exits 1. libfuse 2 has no new releases.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `fuse2lib.sh`. It checks
the SHA-256 of the tarball and its signature by
`ED31791B2C5C1613AF388B8AD113FCAC3C4E599F` (Nikolaus Rath, the
maintainer of libfuse until 2024; the key comes from
keyserver.ubuntu.com). The key expired on 2024-03-11. It made the
signature on 2019-01-04, and gpgv accepts the signature (`VALIDSIG`). The
build checks the tag `fuse-2.9.9` of github.com/libfuse/libfuse at the
commit of `pkg.toml`, and that each file of the commit has the same
bytes in the tarball. It applies the patch, runs `configure` with
`--disable-shared --disable-mtab` and `-std=gnu17` (libfuse 2 is older
than C23, the default of GCC 15), and `make` with `-all-static`. It
strips each program, checks that it is static and its version. It writes
`linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of each program, `fusermount -u` on
a directory that is not a mount (it must fail), the usage of
`mount.fuse`, `fusermount -V` in a `scratch` container, and
`scripts/pkg.py linked`. A mount needs `/dev/fuse` and the right to
mount, so the check runs no mount.

A package that links libfuse 2 (fuse-exfat) builds it from the same
tarball as a `[[dep]]` with `dep_libfuse2` of `fuse2lib.sh`.

## Licence

The helpers are GPL-2.0-only; libfuse 2 is LGPL-2.1-only. The tarball is
a source asset. The binaries also link musl (MIT) and the runtime of
GCC: the GCC Runtime Library Exception 3.1 allows its static link with
no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
