# iperf3

iperf3 3.22.1, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`iperf3`. It links OpenSSL 4.1.1, built from its pinned tarball of
upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.22.1`, or
`3.22.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `iperf3-RELEASE-linux-ARCH.tar.gz` | `./bin/iperf3` |
| `iperf3-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `iperf3-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (openssl).

## Features

On: TCP and UDP tests, IPv4 and IPv6, the JSON output, the server as a
daemon, the authentication of users with RSA keys (OpenSSL), zero copy,
the congestion algorithm option, CPU affinity.
Off: SCTP (it needs lksctp-tools), the shared library libiperf.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (the value of `iperf-3.22.1.tar.gz.sha256` of the release; upstream signs no tarball), the tag `3.22.1` of github.com/esnet/iperf at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds OpenSSL, runs `configure` and `make` with `-all-static`, strips the program, checks that it is static, the version and the authentication feature. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `iperf3 --version`, a test of 1 second over the loopback interface, `iperf3 --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

iperf3 is BSD-3-Clause (cJSON in it is MIT); OpenSSL is Apache-2.0. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
