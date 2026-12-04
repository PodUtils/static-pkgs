# libcap

The tools of libcap 2.78, fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `capsh`, `getcap`, `setcap` and `getpcaps`. Each tool
holds the library libcap.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.78`, or
`2.78.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `libcap-RELEASE-linux-ARCH.tar.gz` | `./bin/capsh`, `./bin/getcap`, `./bin/setcap`, `./bin/getpcaps` |
| `libcap-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `libcap-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each option of the tools (`capsh --print`, `--drop`, `--caps`,
`--iab`, `--user`, `--chroot`, the ambient set, `setcap -n` for a
namespaced root, `getcap -r`), `--version` (a patch of this recipe:
`patches/libcap-2.78-version.patch`).
Off: `captree` (a Go program), the PAM module `pam_cap.so` (a shared
object), the shared library.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `38A644698C69787344E954CE29EE848AE2CCF3F4` (Andrew G. Morgan, the maintainer; the key comes from keyserver.ubuntu.com; the signature signs the uncompressed tar), the tag `libcap-2.78` of git.kernel.org/pub/scm/libs/libcap/libcap.git at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It applies the patch, builds `libcap.a` and the tools with `-static`, strips each tool, checks that it is static, the version and `capsh --print`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each tool, `capsh --print`, `capsh --decode`, `getpcaps`, `setcap` and `getcap` on a file (as root), `capsh --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

libcap is BSD-3-Clause OR GPL-2.0-only. Its tarball and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
