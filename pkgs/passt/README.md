# passt

passt and pasta `2026_10_02.cba3570` (the package version is
`2026.10.02`), user-mode networking for virtual machines (passt) and
network namespaces (pasta), fully static with musl, for a
Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2026.10.02`, or
`2026.10.02.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `passt-RELEASE-linux-ARCH.tar.gz` | `./bin/passt`, `./bin/pasta`; on amd64 also `./bin/passt.avx2`, `./bin/pasta.avx2` |
| `passt-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `passt-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: passt (the QEMU and libvirt socket back end), pasta (`pasta` is a
link to `passt`), the seccomp filters and the sandbox of upstream, IPv4
and IPv6, TCP, UDP, ICMP, DHCP, DHCPv6, NDP, port forwarding.
On amd64: `passt.avx2` and the link `pasta.avx2` (passt runs them when the
CPU has AVX2). Off: the manual pages.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `2026_10_02.cba3570` of passt.top/passt and checks that it is the commit of `pkg.toml`; upstream signs no tarball, and the source asset is the git archive of the commit. It applies `patches/pasta-root-netns.patch` (also a source asset): pasta joins its new network namespace when root starts it (the header of the patch gives the cause and the reproducer). It runs `make passt` with `-static`, strips `passt`, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of `passt` and `pasta`, a command in a new network namespace of `pasta` as the user (skipped when the host allows no user namespace) and as root with `ck_root` (skipped only with no root and no sudo, under qemu-user, when the host refuses a user namespace to root, or when nobody cannot open `/dev/net/tun`), `passt --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

passt is GPL-2.0-or-later AND BSD-3-Clause; the git archive of its commit and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
