# iputils

iputils 20250605, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `ping`, `arping`, `tracepath` and `clockdiff`. It links libcap
2.78, built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`20250605`, or
`20250605.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `iputils-RELEASE-linux-ARCH.tar.gz` | `./bin/ping`, `./bin/arping`, `./bin/tracepath`, `./bin/clockdiff` |
| `iputils-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `iputils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (libcap).

## Features

On: libcap (`ping` and `clockdiff` keep only the capabilities that they
need), IPv4 and IPv6 in `ping` and `tracepath`.
Off: IDN (musl has no `AI_IDN` in `getaddrinfo`), gettext (no message
catalogs), the manual pages. The archive sets no file capability and no
set-user-ID bit: give `ping` the capability `cap_net_raw` (`setcap`), or
allow the ICMP datagram socket (`net.ipv4.ping_group_range`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by the key `2016FEA4858B1C36B32E833AC0DEC2EE72F33A5F` (Petr Vorel, a maintainer of iputils; the key comes from keys.openpgp.org), the tag `20250605` of github.com/iputils/iputils at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds libcap, runs `meson setup` with `-static` and `ninja`, strips each program, checks that it is static, and runs `ping 127.0.0.1`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `-V` of each program, `ping -c 1 127.0.0.1` (skipped with no ICMP socket), `ping -V` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

iputils is GPL-2.0-or-later and BSD-3-Clause; libcap is BSD-3-Clause OR GPL-2.0-only. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
