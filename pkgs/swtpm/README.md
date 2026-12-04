# swtpm

swtpm 0.10.2, the software TPM emulator, fully static with musl, for a
Linux host (each of `hosts` in `pkg.toml`): `swtpm`, `swtpm_setup`, `swtpm_ioctl` and
`swtpm_bios`. They link libtpms 0.10.3 (TPM 1.2 and TPM 2.0), OpenSSL
4.1.1, glib 2.90.2 (with libffi 3.8.2, PCRE2 and zlib), json-glib 1.10.8
and libtasn1 4.21.0, each built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.10.2`, or
`0.10.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `swtpm-RELEASE-linux-ARCH.tar.gz` | `./bin/swtpm`, `./bin/swtpm_setup`, `./bin/swtpm_ioctl`, `./bin/swtpm_bios` |
| `swtpm-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `swtpm-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, openssl, pcre2, libffi, glib, json-glib, libtasn1, libtpms, gmp).

## Features

On: TPM 1.2 and TPM 2.0 (libtpms with the libcrypto of OpenSSL), the
socket and character device interfaces (`swtpm socket`, `swtpm chardev`,
the use of QEMU), the encrypted state (`--key`), `swtpm_setup` (the
state of a new TPM, the endorsement key, the PCR banks; JSON with
json-glib), `swtpm_ioctl`, `swtpm_bios`.
Off: GnuTLS (`swtpm_cert` and `swtpm_localca` need it: `swtpm_setup`
makes no EK and platform certificates), CUSE (`swtpm cuse` needs
libfuse), seccomp (libseccomp is not a `[[dep]]`), SELinux, the Python
scripts of the tests.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the GitHub archive of the tag and its signature by `B818B9CADF9089C2D5CEC66B75AD65802A0B4211` (Stefan Berger, the author; the key comes from keys.openpgp.org), the tag `v0.10.2` of github.com/stefanberger/swtpm at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the archive. It builds zlib, OpenSSL, PCRE2, libffi, glib, json-glib, libtasn1 and libtpms, runs `autogen.sh`, `configure` and `make` with `-all-static`, strips each program, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` (`-v` of `swtpm_bios`) of each program, `swtpm --print-capabilities`, a TPM 2.0 state of `swtpm_setup`, `swtpm_ioctl -g` and `-s` on a running `swtpm`, `swtpm --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

swtpm and libtpms are BSD-3-Clause; OpenSSL is Apache-2.0; glib, json-glib and libtasn1 are LGPL-2.1-or-later; libffi is MIT; PCRE2 is BSD-3-Clause WITH PCRE2-exception; zlib is Zlib. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
