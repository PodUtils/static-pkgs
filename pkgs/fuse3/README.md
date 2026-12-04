# fuse3

The helpers of libfuse 3.18.3, fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `fusermount3` and `mount.fuse3`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.18.3`, or
`3.18.3.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `fuse3-RELEASE-linux-ARCH.tar.gz` | `./bin/fusermount3`, `./bin/mount.fuse3` |
| `fuse3-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `fuse3-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `fuse-3.18.3.tar.gz` of upstream,
its signature `fuse-3.18.3.tar.gz.sig` (signify), and the patch
`mount-fuse-version.patch`.

## Install

`fusermount3` mounts for a user that is not root only when it is setuid
root. The archive holds it as a normal file with mode 0755. To let users
mount, install it as root:

```sh
install -o root -g root -m 4755 bin/fusermount3 /usr/bin/fusermount3
```

A program that links libfuse3 runs `/usr/bin/fusermount3`, else
`fusermount3` of `PATH`. Both programs read `/etc/fuse.conf` when it
exists (for example `user_allow_other`).

## Features

On: each option of `fusermount3` (`-u`, `-z`, `-o`, `auto_unmount`) and
of `mount.fuse3` (`setuid=`, `drop_privileges`, the types
`mount.fuse3 TYPE#SOURCE`). Off: fuse-over-io-uring (it needs liburing
and libnuma, and only the library uses it, not the helpers), the examples
and the tests of libfuse, the udev rule and the init script (the
archive has the programs only).

## Patch

`patches/mount-fuse-version.patch`: `mount.fuse3 -V` (or `--version`)
prints `mount.fuse3 version: VERSION`. Upstream `mount.fuse3` has no
option for its version, and each binary of a release reports its version
(`AGENTS.md`). Reproducer: `mount.fuse3 -V` of upstream prints its usage
and exits 1. Check it again on each upgrade of libfuse.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball, the tag `fuse-3.18.3` of github.com/libfuse/libfuse at the
commit of `pkg.toml`, and that each file of the commit has the same
bytes in the tarball. libfuse signs its tarballs with signify, not with
OpenPGP: `fuselib.sh` checks the Ed25519 signature with openssl and the
key `keys/fuse-3.18.pub`. The key is `signify/fuse-3.18.pub` of the tag
(key number `ba80c9cdacaa7fcd`), and the build checks that the tarball
has the same key. Then the build applies the patch and runs meson with
`--default-library=static`, `-Dexamples=false`, `-Dtests=false`,
`-Duseroot=false` and `-Denable-io-uring=false`, and links each program
with `-static`. It strips each program, checks that it is static and its
version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of both programs, `fusermount3 -u`
on a directory that is not a mount (it must fail), the usage of
`mount.fuse3`, `fusermount3 -V` in a `scratch` container, and
`scripts/pkg.py linked`. A mount needs `/dev/fuse` and the right to
mount, so the check runs no mount.

A package that links libfuse3 (fuse-overlayfs) builds it from the same
tarball as a `[[dep]]` with `dep_libfuse3` of `fuselib.sh`.

## Licence

`fusermount3` and `mount.fuse3` are GPL-2.0-only; libfuse3 is
LGPL-2.1-only. The tarball is a source asset. The binaries also link musl
(MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
