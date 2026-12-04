# wget

GNU Wget 1.25.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links OpenSSL 4.1.1, zlib 1.4, PCRE2 10.49, c-ares 1.34.9,
libidn2 2.3.8 with libunistring 1.5, and libpsl 0.23.3, each built from
its pinned source of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.25.0`, or
`1.25.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `wget-RELEASE-linux-ARCH.tar.gz` | `./bin/wget` |
| `wget-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `wget-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, openssl, pcre2, c-ares, libunistring, libidn2, libpsl).

## Features

On: HTTP, HTTPS, FTP, FTPS, the TLS of OpenSSL (the CA file
`/etc/ssl/cert.pem` and the hashed directory `/etc/ssl/certs`;
`--ca-certificate` and `--ca-directory` change them), compression
(`--compression`), PCRE2 patterns (`--regex-type pcre`), asynchronous DNS
(c-ares), IDN, the Public Suffix List of cookies, HSTS, `wgetrc` of
`/etc/wgetrc`. Off: Metalink, GPGME, the translations (NLS). Wget2 (the
next version of Wget) is a separate program and not in this package.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `7845120B07CBD8D6ECE5FF2B2A1743EDA91A35B6` (Darshit Shah; a subkey signs; the key is in `gnu-keyring.gpg` of ftp.gnu.org; it expired after the signature), the tag `v1.25.0` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball, but `ChangeLog` (the release writes it from the log of git). It builds each `[[dep]]` from its checked source, runs `configure --with-ssl=openssl` with each library and `-static`, and `make`. It strips `wget`, checks that it is static, the version and the features. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version` and the features, a file of a local HTTP server (`python3 -m http.server`, when there is `python3`), `wget --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU Wget is GPL-3.0-or-later with an exception to link OpenSSL. OpenSSL is Apache-2.0, zlib is Zlib, PCRE2 is BSD-3-Clause WITH PCRE2-exception, c-ares and libpsl are MIT (the Public Suffix List is MPL-2.0), libidn2 and libunistring are LGPL-3.0-or-later OR GPL-2.0-or-later. Their source is an asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
