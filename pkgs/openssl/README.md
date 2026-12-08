# openssl

The `openssl` command of OpenSSL 4.1.1, fully static with musl, for a
Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64). The providers default, legacy and base are in
the binary (`no-module`). It links zlib 1.4, brotli 1.2.1 and zstd 1.6.0
(the compression of certificates), each built from its pinned source of
upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.1.1`, or
`4.1.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `openssl-RELEASE-linux-ARCH.tar.gz` | `./bin/openssl` |
| `openssl-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `openssl-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `openssl-4.1.1.tar.gz` and its
signature `.asc`, and the source of zlib, brotli (the git archive of the
commit of the tag) and zstd.

## Use

`OPENSSLDIR` is `/etc/ssl`: `openssl` reads `/etc/ssl/openssl.cnf`, the
CA file `/etc/ssl/cert.pem` and the hashed directory `/etc/ssl/certs`.
`openssl rehash` replaces the script `c_rehash`.

## Features

On: all algorithms of the providers default and legacy (`-provider
legacy`), KTLS, the 64-bit code of the NIST curves, MD2, RC5 and the weak
ciphers (for tests of old peers), the compression of certificates with
zlib, brotli and zstd. Off: shared modules (a static program cannot load
one), the FIPS provider (a module), engines (OpenSSL 4 has none).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `B146647E45A7B33947AB226B2A2C87D161692D40` (the release
key of OpenSSL), the tag `openssl-4.1.1` at the commit of `pkg.toml`, and
that each file of the commit has the same bytes in the tarball. It builds
zlib, zstd and brotli, runs `Configure` with the options above and
`-static`, and `make`. It strips `openssl`, checks that it is static, the
version, `OPENSSLDIR`, the legacy provider, a certificate and SHA3. It
writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `openssl version`, `OPENSSLDIR`, the
legacy provider and RC5, a key, a certificate, a signature and its
verification, a TLS 1.3 session of `s_client` to `s_server` on a local
port, `openssl version` in a `scratch` container, and `scripts/pkg.py
linked`.

## Post-quantum

Measured on `openssl-4.1.1.1` (linux-amd64) on 2026-12-08:

* `openssl list -kem-algorithms` shows ML-KEM-512, ML-KEM-768, and
  ML-KEM-1024.
* `openssl list -signature-algorithms` shows ML-DSA-44, ML-DSA-65,
  ML-DSA-87, and the twelve SLH-DSA sets.
* `openssl list -tls-groups` shows the hybrid groups X25519MLKEM768,
  SecP256r1MLKEM768, SecP384r1MLKEM1024, and curveSM2MLKEM768, and the
  pure groups MLKEM512, MLKEM768, and MLKEM1024.
* A local `openssl s_server` and `openssl s_client` with `-groups
  X25519MLKEM768` negotiate the group `X25519MLKEM768` (TLS 1.3).
* All of these are in the default provider. No build option is needed.

## Licence

OpenSSL is Apache-2.0. zlib is Zlib, brotli is MIT, zstd is BSD-3-Clause
OR GPL-2.0-only. The binary also links musl (MIT) and the runtime of GCC:
the GCC Runtime Library Exception 3.1 allows its static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
