# netcat

`nc` of LibreSSL 4.4.1 (OpenBSD netcat), with TLS by libtls of the same
build, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.4.1`, or
`4.4.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `netcat-RELEASE-linux-ARCH.tar.gz` | `./bin/nc` |
| `netcat-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `netcat-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `libressl-4.4.1.tar.gz`, the release
tarball of LibreSSL portable, its signature `libressl-4.4.1.tar.gz.asc`,
and the patches `netcat-4.4.1-version.patch` and
`netcat-4.4.1-s390x.patch` (the arch s390x of LibreSSL, with no assembly).

## Features

On: each option of OpenBSD netcat: TCP and UDP (`-u`), IPv4 and IPv6,
listen (`-l`), sockets of the file system (`-U`), port scans (`-z`),
SOCKS and HTTP proxies (`-X`, `-x`), and TLS (`-c`) with libtls,
libssl and libcrypto of LibreSSL 4.4.1 in the binary. The default CA
file of TLS is `/etc/ssl/cert.pem` (`OPENSSLDIR` `/etc/ssl`); `-R` gives
another file (for example `/etc/ssl/certs/ca-certificates.crt` on
Debian). `--version` as the one argument (a patch of this recipe:
`patches/netcat-4.4.1-version.patch`): nc prints `nc (OpenBSD netcat)
LibreSSL 4.4.1` and exits 0.

Off: the other programs of LibreSSL (`openssl`, `ocspcheck`), the
shared libraries, and the manual page.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`. It
follows the recipe of soarpkgs 55c774a
(`binaries/netcat/static.nixpkgs.libressl.yaml`, `pkgsStatic.netcat` of
nixpkgs): the cmake build of LibreSSL with `ENABLE_NC`.

1. It downloads the release tarball of cdn.openbsd.org (the CDN of the
   OpenBSD mirrors) and checks its SHA-256 and its signature by the key
   of Brent Cook, the release manager of LibreSSL portable (`keys/`,
   `libressl.asc` of ftp.openbsd.org). It fetches the tag `v4.4.1` of
   github.com/libressl/portable, checks that the tag is the commit of
   `pkg.toml`, and checks that each file of the commit is in the tarball
   with the same bytes (but `ChangeLog`, which has the date of the
   release). The tarball also holds the sources of OpenBSD.
2. It applies the patches, and runs cmake for the target `nc` with
   `-static`. GNU ld writes the map of the link.
3. It strips the binary, checks that it is static and its version. It
   writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `nc --version`, a line over TCP, over a
socket of the file system (`-U`), and over TLS (`-c`, with a certificate
that `openssl` of the host makes; the client checks the certificate),
`nc --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

nc (`apps/nc` of LibreSSL) is BSD-3-Clause. libtls is ISC. libssl and
libcrypto of LibreSSL are under the OpenSSL and SSLeay licences and ISC
(`COPYING` of the source). The release tarball, its signature and the
patches are source assets. The binary also links musl (MIT) and the
runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static
link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
