# grep

GNU grep 3.12, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64),
with PCRE2 10.49 (`grep -P`), built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.12`, or
`3.12.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `grep-RELEASE-linux-ARCH.tar.gz` | `./bin/grep` |
| `grep-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `grep-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (pcre2).

## Features

On: basic, extended, fixed and Perl (PCRE2 with its JIT) patterns, all
options of GNU grep. Off: the translations (NLS), the scripts `egrep` and
`fgrep` (use `grep -E` and `grep -F`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `155D3FC500C834486D1EEA677FD9FCCB000BEEEE` (Jim Meyering; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag `v3.12` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds PCRE2, runs `configure --enable-perl-regexp` with `-static` and `make`, strips `grep`, checks that it is static, the version, and patterns of `-P` and `-E`. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version`, basic, extended, fixed and Perl patterns, `grep --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU grep is GPL-3.0-or-later; PCRE2 is BSD-3-Clause WITH PCRE2-exception. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
