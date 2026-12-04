# slirp4netns

slirp4netns 1.3.7, the user-mode network of a network namespace for a
user that is not root (rootless containers), fully static with musl, for
a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links libslirp 4.9.7, glib 2.88.4 and
libseccomp 2.6.2, each built from its pinned source.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.3.7`, or
`1.3.7.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `slirp4netns-RELEASE-linux-ARCH.tar.gz` | `./bin/slirp4netns` |
| `slirp4netns-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `slirp4netns-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `slirp4netns-1.3.7.tar.xz` (the git
archive of the commit of the tag; upstream publishes no source tarball),
`libslirp-4.9.7.tar.xz` (the git archive of its tag),
`glib-2.88.4.tar.xz`, `libseccomp-2.6.2.tar.gz` and its signature, and
`libcap-2.78.tar.xz` and its signature.

The release of upstream has static binaries, but they link LGPL
libraries with no source asset. This recipe builds from the source.

## Features

On: each option of slirp4netns 1.3.7 (`--configure`, `--mtu`,
`--disable-host-loopback`, `--enable-sandbox`, `--enable-seccomp`, the
API socket `--api-socket`, `--cidr`, `--enable-ipv6`, `--netns-type`,
`--userns-path`), libslirp 4.9.7, the seccomp filter of libseccomp.
Off in glib: libmount, SELinux, xattr, NLS (as the build of
`pkgs/qemu`).

libcap: `sandbox.c` takes the header `sys/capability.h` of libcap, but
calls `capget` and `capset` of Linux itself. The link takes no file of
libcap; the build builds libcap for its header and `libcap.pc`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the tag `v1.3.7` of
github.com/rootless-containers/slirp4netns: the commit of `pkg.toml`, and
a tag object signed by `C020EA876CE4E06C7AB95AEF49524C6F9F638F1A`
(Akihiro Suda, the maintainer; the key comes from keys.openpgp.org, and
keyserver.ubuntu.com has an expired copy). It builds each `[[dep]]` from
its checked source: libcap (signature by
`38A644698C69787344E954CE29EE848AE2CCF3F4`, the pin and key of
`pkgs/bubblewrap`), libseccomp (signature by
`47A68FCE37C7D7024FD65E11356CE62C2B524099`, Tom Hromatka; the key comes
from keys.openpgp.org), glib (the SHA-256 of `glib-2.88.4.sha256sum` of
GNOME; the pin of `pkgs/qemu`) and libslirp (the tag `v4.9.7` at its
commit; the pin of `pkgs/qemu`). glib takes pcre2, libffi and zlib of
Alpine (BSD-3-Clause, MIT, Zlib). Then it runs `autogen.sh`,
`configure` and `make` with `-static`. It strips the program, checks
that it is static, and its versions of slirp4netns, libslirp and
libseccomp. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `--version` (slirp4netns, libslirp,
libseccomp), the usage with no PID. When the host lets a user make a user
and network namespace (`unshare -rn`) and has `/dev/net/tun`,
slirp4netns configures `tap0` in it with `--enable-seccomp`, and the
check reads the address `10.0.2.100` in `/proc/net/fib_trie` of the
namespace. Then `--version` in a `scratch` container, and `scripts/pkg.py
linked`.

## Licence

slirp4netns is GPL-2.0-or-later (`vendor/parson` is MIT). libslirp is
BSD-3-Clause, glib is LGPL-2.1-or-later, libseccomp is LGPL-2.1-only.
The source of each is an asset. The binary also links musl (MIT), pcre2
of Alpine (BSD-3-Clause) and the runtime of GCC: the GCC Runtime Library
Exception 3.1 allows its static link with no condition on the source
(`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
