# openvpn

OpenVPN 2.7.10, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64):
`openvpn`. It links OpenSSL 4.1.1, LZO 2.10, LZ4 1.11.1, libnl 3.12.0
(libnl-genl) and libcap-ng 1.0, each built from its pinned source of
upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.7.10`, or
`2.7.10.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `openvpn-RELEASE-linux-ARCH.tar.gz` | `./bin/openvpn` |
| `openvpn-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `openvpn-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (openssl, lzo, lz4, libnl, libcap-ng).

## Features

On: OpenSSL (TLS 1.3, each cipher and digest of OpenSSL 4), the data
channel offload of the kernel (`ovpn-dco`: the kernel module of
OpenVPN, through generic netlink), LZO and LZ4 compression, the
management interface, NTLM proxy authentication, `--fragment`,
`--port-share`, the TUN and TAP devices, the scripts of `--up` and
`--down`.
Off: plugins (`--plugin`: a static program cannot load a shared object;
use scripts), PKCS#11 (pkcs11-helper is not a `[[dep]]`), systemd and
SELinux.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `F554A3687412CFFEBDEFE0A312F5F7B42F2B01E7` (OpenVPN - Security Mailing List; the signing subkey is `33DA8C9EAE0EAE8C73172C10822F6DF096D04874`; the key comes from keys.openpgp.org), the tag `v2.7.10` of github.com/OpenVPN/openvpn at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds OpenSSL, LZO, LZ4, libnl and libcap-ng, runs `configure --enable-dco` and `make` with `-all-static`, strips the program, checks that it is static and the version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `openvpn --version` with SSL, LZO, LZ4 and DCO, `--genkey`, `--show-ciphers`, `--test-crypto` with AES-256-GCM and ChaCha20-Poly1305, `openvpn --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

OpenVPN is GPL-2.0-only with an exception for OpenSSL; OpenSSL is Apache-2.0; LZO is GPL-2.0-or-later; LZ4 is BSD-2-Clause; libnl is LGPL-2.1-only; libcap-ng is LGPL-2.1-or-later. Their sources are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
