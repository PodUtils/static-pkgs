# curl

curl 8.23.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64),
with each optional library that builds static: OpenSSL 4.1.1, nghttp2
(HTTP/2), ngtcp2 and nghttp3 (HTTP/3 by the QUIC API of OpenSSL), c-ares
(asynchronous DNS), libssh2 (SCP, SFTP), zstd, brotli, zlib, libidn2 with
libunistring (IDN), and libpsl (the Public Suffix List of cookies). Each
library is built from its pinned source of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`8.23.0`, or
`8.23.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `curl-RELEASE-linux-ARCH.tar.gz` | `./bin/curl` |
| `curl-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `curl-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `curl-8.23.0.tar.xz` and its
signature `.asc`, and the source of each `[[dep]]` of `pkg.toml` with its
signature (brotli publishes no tarball: its source asset is the git
archive of the commit of the tag).

## CA certificates

curl reads the hashed directory `/etc/ssl/certs` of the host (Alpine,
Debian, Ubuntu, Fedora and Arch have it). Give another file or directory
with `--cacert`, `--capath`, `CURL_CA_BUNDLE`, `SSL_CERT_FILE` or
`SSL_CERT_DIR`.

## Features

On: HTTP/1.1, HTTP/2, HTTP/3, HTTPS proxy, ECH, HTTPS RR, the export of
TLS sessions, alt-svc, HSTS, IDN, PSL, the protocols dict, file, ftp,
ftps, gopher, gophers, http, https, imap, imaps, ipfs, ipns, mqtt, mqtts,
pop3, pop3s, rtsp, scp, sftp, smtp, smtps, telnet, tftp, ws, wss, and the
encodings gzip, deflate, br and zstd.

Off: LDAP (OpenLDAP is a large dependency with SASL), RTMP (librtmp has no
release), GSASL and Kerberos (GSS-API), the manual (`--manual`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`:

1. It runs `apk upgrade` and installs the C toolchain, `perl`, `cmake`
   and `samurai`. `components.txt` records the packages of Alpine.
2. It checks the SHA-256 of the tarball and its signature by
   `27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2` (Daniel Stenberg). It
   fetches the tag `curl-8_23_0`, checks that it is the commit of
   `pkg.toml`, and checks that each file of the commit has the same bytes
   in the tarball, but `include/curl/curlver.h` and `src/tool_version.h`:
   the release script of curl writes the version and the date into them.
3. It builds each `[[dep]]` from its source, after the check of its
   SHA-256 and signature (or the commit of its tag): static libraries in
   `/work/deps/NAME`.
4. It runs `configure` with each library and `--with-ca-path=/etc/ssl/certs`,
   and `make` with `-static`.
5. It strips `curl`, checks that it is static, that `curl --version`
   reports the version, OpenSSL 4, each feature and each protocol above,
   and that `curl` reads a file URL.
6. It reads the map of GNU ld of the link (`scripts/link-inputs.py`) and
   writes `linked.txt`.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, the features and protocols,
a file URL, a file of a local HTTP server (`python3 -m http.server`, when
there is `python3`), `--version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Post-quantum

Measured on `curl-8.23.0.1` (linux-amd64) on 2026-12-08:

* `curl -V` shows OpenSSL 4.1.1 as the TLS backend, with HTTP/3
  (ngtcp2) and ECH.
* `curl --curves X25519MLKEM768 -v https://www.google.com/` and
  `https://pq.cloudflareresearch.com/` give `TLSv1.3 /
  TLS_AES_256_GCM_SHA384 / X25519MLKEM768`. The same with `--curves
  x25519` gives `x25519`. The test ran through a tunnel proxy (CONNECT);
  the certificate issuer was the true one.
* The `kex` line of `pq.cloudflareresearch.com/cdn-cgi/trace` reports
  `X25519MLKEM768`.
* The default curve list of OpenSSL 4.1.1 offers the hybrid group, so
  no option is needed. No build option is needed.

## Licence

curl is under the curl licence (an MIT-style licence). OpenSSL is
Apache-2.0; zlib is Zlib; zstd is BSD-3-Clause OR GPL-2.0-only; brotli,
nghttp2, nghttp3, ngtcp2 and c-ares are MIT; libssh2 is BSD-3-Clause;
libpsl is MIT, and its built-in Public Suffix List is MPL-2.0; libidn2 and
libunistring are LGPL-3.0-or-later OR GPL-2.0-or-later. The source of each
is an asset. The binary also links musl (MIT) and the runtime of GCC: the
GCC Runtime Library Exception 3.1 allows its static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
