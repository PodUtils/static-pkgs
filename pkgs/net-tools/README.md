# net-tools

net-tools 2.10, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`arp`, `hostname` (and the links `dnsdomainname`, `domainname`,
`nisdomainname`, `ypdomainname`), `ifconfig`, `ipmaddr`, `iptunnel`,
`mii-tool`, `nameif`, `netstat`, `plipconfig`, `rarp`, `route` and
`slattach`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.10`, or
`2.10.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `net-tools-RELEASE-linux-ARCH.tar.gz` | `./bin/arp`, `./bin/hostname`, `./bin/ifconfig`, `./bin/ipmaddr`, `./bin/iptunnel`, `./bin/mii-tool`, `./bin/nameif`, `./bin/netstat`, `./bin/plipconfig`, `./bin/rarp`, `./bin/route`, `./bin/slattach`, `./bin/dnsdomainname`, `./bin/domainname`, `./bin/nisdomainname`, `./bin/ypdomainname` |
| `net-tools-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `net-tools-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: the defaults of `config.in`: the protocol families UNIX, INET, INET6,
IPX, AppleTalk, AX.25, NET/ROM, Rose and X.25, each usual hardware type
(Ethernet, ARCnet, SLIP, PPP, IPIP, tunnels, FDDI, HIPPI, Token Ring,
Frame Relay, IrDA, InfiniBand, ...), the statistics of `netstat`,
`netstat -p`, `arp`, `rarp`, `hostname`, `iptunnel`, `ipmaddr`,
`mii-tool`, `plipconfig`, `slattach`, `nameif -V` (a patch of this
recipe: `patches/net-tools-2.10-nameif-version.patch`).
Off: NLS (no message catalogs), the families Econet and DECnet (off in
the defaults). iproute2 (pkgs/iproute2) replaces most of these tools.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream signs no tarball of 2.10), the tag `v2.10` of git.code.sf.net/p/net-tools/code at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It applies the patch, runs `configure.sh` with the defaults of `config.in` and `make` with `-static`, strips each program, checks that it is static, the version and `ifconfig lo`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `-V` of each program, `ifconfig`, `netstat`, `route`, `arp` and `hostname` on the host, `ifconfig lo` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

net-tools is GPL-2.0-or-later. Its tarball and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
