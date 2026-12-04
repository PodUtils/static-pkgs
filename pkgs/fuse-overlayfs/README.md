# fuse-overlayfs

fuse-overlayfs 1.18, an overlay file system in user space (FUSE), fully
static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links libfuse
3.18.3, built from its pinned tarball.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.18`, or
`1.18.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `fuse-overlayfs-RELEASE-linux-ARCH.tar.gz` | `./bin/fuse-overlayfs` |
| `fuse-overlayfs-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `fuse-overlayfs-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `fuse-overlayfs-1.18.tar.xz` (the
git archive of the commit of the tag; upstream publishes no source
tarball) and `fuse-3.18.3.tar.gz` of libfuse.

## Use

A user that is not root mounts with `fusermount3` of the package `fuse3`
(setuid root, in `/usr/bin` or in `PATH`). In a user namespace with
`/dev/fuse`, fuse-overlayfs mounts with no helper.

## Features

On: each option of fuse-overlayfs 1.18 (`lowerdir`, `upperdir`,
`workdir`, `uidmapping`, `gidmapping`, `squash_to_root`, `xino`,
`volatile`, `noacl`), `copy_file_range`, `statx`, the `readdir` cache of
libfuse. Off: the plugins (`plugins=`): they are shared objects that
`dlopen` loads, and `dlopen` of musl loads nothing in a static binary.
Off in libfuse: fuse-over-io-uring (it needs liburing and libnuma).

The release of upstream has static binaries, but they link LGPL
libraries with no source asset. This recipe builds from the source.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `pkgs/fuse3/fuselib.sh`.
It checks the tag `v1.18` of github.com/containers/fuse-overlayfs: the
commit of `pkg.toml`, and a tag object signed by
`AC404C1C0BF735C63FF4D562263D6DF2E163E1EA` (Giuseppe Scrivano, the
maintainer; the subkey `AF60FCA3CDAA6DEAD157EA3A67E38F7A8BA21772`
signs). The key comes from https://github.com/giuseppe.gpg, and
keys.openpgp.org has the same key. It checks the SHA-256 of the tarball
of libfuse and its signature of signify by `keys/fuse-3.18.pub` (the key
of `pkgs/fuse3`), and builds the static libfuse3 with meson. Then it runs
`autogen.sh`, `configure` and `make` with `-static`. It strips the
program, checks that it is static, its version and the version of
libfuse. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` (fuse-overlayfs and libfuse),
the refusal of `-o redirect_dir=on`, `--version` in a `scratch`
container, and `scripts/pkg.py linked`. A mount needs `/dev/fuse` and the
right to mount, so the check runs no mount.

## Licence

fuse-overlayfs is GPL-2.0-or-later; its `lib/` is of gnulib. libfuse3 is
LGPL-2.1-only. The source of each is an asset. The binary also links
musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
