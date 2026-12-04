# iproute2

iproute2 7.3.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`ip`, `ss`, `tc`, `bridge`, `devlink`, `dcb`, `dpll`, `genl`, `ifstat`,
`lnstat`, `netshaper`, `nstat`, `rdma`, `rtacct`, `rtmon`, `tipc` and
`vdpa`. It links libmnl 1.0.5 and libcap 2.78, each built from its
pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`7.3.0`, or
`7.3.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `iproute2-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program above |
| `iproute2-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `iproute2-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `iproute2-7.3.0.tar.xz` and its
signature `.tar.sign`, and the tarballs of libmnl and libcap with their
signatures.

## Use

The programs read the configuration of `/etc/iproute2` and
`/usr/share/iproute2` (`rt_tables`, `rt_protos` and others) when they
exist; with none, they use the built-in names.

## Features

On: libmnl (`devlink`, `rdma`, `dcb`, `dpll`, `vdpa`, `netshaper`, the
extended errors of netlink), libcap, the network namespaces (`ip netns`),
color (auto). Off: libbpf and libelf (the BPF objects of `tc` and `ip`),
SELinux, Berkeley DB (`arpd`), the scripts `routel` and `ifcfg`. The
modules of `tc` that need `dlopen` (`m_xt`) are not in a static build.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
the signature of the uncompressed tar by
`9F6FC345B05BE7E766B83C8F80A77F6095CDE47E` (Stephen Hemminger), the tag
`v7.3.0` at the commit of `pkg.toml`, and that each file of the commit
has the same bytes in the tarball. It builds libmnl and libcap, runs
`configure --libbpf_force off`, checks that it finds libmnl and libcap,
and runs `make SHARED_LIBS=n` with `-static`. It keeps each ELF program
of `sbin`, strips it, checks that it is static, the version, and that
`ip`, `ss`, `tc` and `bridge` run. It writes `linked.txt` from the maps of
GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of six programs, `ip link`, `ip
addr`, `ss` and `tc` on the loopback, `ip -V` in a `scratch` container,
and `scripts/pkg.py linked`.

## Licence

iproute2 is GPL-2.0-or-later; libmnl is LGPL-2.1-or-later; libcap is
BSD-3-Clause OR GPL-2.0-only. Their tarballs are source assets. The
binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
