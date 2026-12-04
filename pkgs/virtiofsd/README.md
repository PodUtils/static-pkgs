# virtiofsd

virtiofsd 1.15.0, the vhost-user virtio-fs device backend that shares a
directory of the host with a virtual machine (QEMU, cloud-hypervisor),
fully static with musl, for a Linux host (each of `hosts` in `pkg.toml`).

Hosts: the 64-bit hosts only (amd64, arm64, riscv64, ppc64le, s390x,
loongarch64). The crate `vm-memory` 0.18.0 (rust-vmm) of the link stops
the build of a 32-bit target (`compile_error!` in `src/lib.rs`): no
i686, armv7 or armv6.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.15.0`, or
`1.15.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `virtiofsd-RELEASE-linux-ARCH.tar.gz` | `./bin/virtiofsd` |
| `virtiofsd-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `virtiofsd-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `virtiofsd-1.15.0.crate` (the crate
of crates.io), `virtiofsd-1.15.0-vendor.tar.xz` (each crate of
`Cargo.lock`, `cargo vendor`), `libseccomp-2.6.2.tar.gz` and its
signature, and `libcap-ng-1.0.tar.xz` (the git archive of the tag).

## Features

On: the features `seccomp` (the seccomp sandbox, libseccomp) and
`postcopy` (the post-copy migration of vhost-user), the capabilities of
the daemon (libcap-ng), the sandboxes `namespace`, `chroot` and `none`.
`virtiofsd --version` reports the version; `--print-capabilities` gives
the vhost-user capabilities.

Off: the feature `xen`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`; the crate and its vendored
crates are as in `pkgs/ripgrep`. soarpkgs 55c774a has no recipe of
virtiofsd: the source is the official upstream
(gitlab.com/virtio-fs/virtiofsd).

1. It downloads the crate and checks its SHA-256 (the `cksum` of the
   index of crates.io), the commit of `.cargo_vcs_info.json`, that the
   tag `v1.15.0` is that commit, and that each file of the commit is in
   the crate with the same bytes (but `Cargo.toml` and `Cargo.lock`).
2. It builds libseccomp (its signature by `keys/`) and libcap-ng from
   their pinned sources, static only.
3. `cargo vendor` writes the vendored crates (the source asset); cargo
   builds with `crt-static` and the static libraries
   (`LIBSECCOMP_LINK_TYPE`, `LIBCAPNG_LINK_TYPE`). GNU ld writes the map
   of the link.
4. It strips the binary, checks that it is static, its version, `--help`
   and `--print-capabilities`. It writes `linked.txt` from the map of
   GNU ld (`cargo-linked.py`, as `pkgs/ripgrep`).

`check.sh` runs after the build: the member, `check-static.sh` of
podcrates, `virtiofsd --version`, `--print-capabilities` and `--help`,
a daemon with no root (`--sandbox none`) that listens on a vhost-user
socket for a directory and stops on SIGTERM, `virtiofsd --version` in a
`scratch` container, and `scripts/pkg.py linked`.

## Licence

virtiofsd is Apache-2.0 AND BSD-3-Clause (`LICENSE-APACHE`,
`LICENSE-BSD-3-Clause`). Each crate of the link has the licence of its
`Cargo.toml` (the column LICENCE of `linked.txt`). libseccomp is
LGPL-2.1-only and libcap-ng is LGPL-2.1-or-later; their source is an
asset. The binary also links musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
