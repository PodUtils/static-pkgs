# sed

GNU sed 4.10, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64),
with the ACLs of libacl (acl 2.4.0, attr 2.6.0), each built from its
pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.10`, or
`4.10.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `sed-RELEASE-linux-ARCH.tar.gz` | `./bin/sed` |
| `sed-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `sed-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (attr, acl).

## Features

On: all options of GNU sed, extended patterns (-E), in-place edits (-i)
that keep the ACLs of the file. Off: SELinux contexts, the translations
(NLS).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `155D3FC500C834486D1EEA677FD9FCCB000BEEEE` (Jim Meyering; the key is in `gnu-keyring.gpg` of ftp.gnu.org), the tag `v4.10` of `git.savannah.gnu.org` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds attr and acl, runs `configure --enable-acl` with `-static` and `make`, strips `sed`, checks that it is static, the version and a substitution. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version`, substitutions, `sed -i`, `sed --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU sed is GPL-3.0-or-later; acl and attr are LGPL-2.1-or-later. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
