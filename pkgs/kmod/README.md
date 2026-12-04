# kmod

kmod 34.4, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`kmod` and the links `depmod`, `insmod`, `lsmod`, `modinfo`, `modprobe`
and `rmmod`. It links zstd 1.6.0, liblzma of xz 5.8.4, zlib 1.4 and
OpenSSL 4.1.1, each built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`34.4`, or
`34.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `kmod-RELEASE-linux-ARCH.tar.gz` | `./bin/kmod`, `./bin/depmod`, `./bin/insmod`, `./bin/lsmod`, `./bin/modinfo`, `./bin/modprobe`, `./bin/rmmod` |
| `kmod-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `kmod-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, xz, zstd, openssl).

## Features

On: the modules compressed with zstd, xz and gzip, the signatures of
modules (`modinfo` with OpenSSL), the configuration of `/etc/modprobe.d`,
`/run/modprobe.d` and `/usr/lib/modprobe.d`, the modules of
`/lib/modules`. Off: the dlopen of the compression libraries (a static
program links them), the manual pages.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and the signature of the uncompressed tar by `EAB33C9690013C733916AC839BA2A5A630CBEA53` (Lucas De Marchi, the maintainer; the key comes from keyserver.ubuntu.com), the tag `v34.4` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds zlib, xz, zstd and OpenSSL, runs `meson setup --default-library=static --prefer-static` with each feature and `-static`, and `ninja`. It strips `kmod`, checks that it is static, the version and the features. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of `kmod` and `modprobe` and the features, `lsmod`, `depmod` on an empty tree of modules, `kmod --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

The tools of kmod are GPL-2.0-or-later and libkmod is LGPL-2.1-or-later. zstd is BSD-3-Clause OR GPL-2.0-only, liblzma is 0BSD, zlib is Zlib, OpenSSL is Apache-2.0. Their source is an asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
