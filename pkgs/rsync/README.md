# rsync

rsync 3.5.2, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64). It
links OpenSSL 4.1.1, xxhash 0.8.4, zstd 1.6.0, lz4 1.11.1, attr 2.6.0
and acl 2.4.0, each built from its pinned source of upstream, and uses
its built-in popt and zlib.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.5.2`, or
`3.5.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `rsync-RELEASE-linux-ARCH.tar.gz` | `./bin/rsync` |
| `rsync-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `rsync-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (openssl, xxhash, zstd, lz4, attr, acl).

## Features

On: the checksums xxh128, xxh3, xxh64, md5 and md4 (OpenSSL and
xxhash), the compressions zstd, lz4 and zlib, ACLs (`-A`), extended
attributes (`-X`), iconv (`--iconv`), the daemon (`--daemon`), SSH and
rsh transports. Off: the manual pages (`md2man`), IDN of host names (libidn2).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `C0E1054505704F757D925AB26A64E8AA2EFBCF5D` (the key comes from keys.openpgp.org; a subkey signs), the tag `v3.5.2` of github.com/RsyncProject/rsync at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds each `[[dep]]` from its checked source, runs `configure` with each feature and `-static`, and `make`. It strips `rsync`, checks that it is static, the version and the features. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version` and the features, a copy of a tree with each checksum and each compression, a second run that copies nothing, `rsync --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

rsync is GPL-3.0-or-later (with the built-in popt, MIT, and zlib, Zlib). OpenSSL is Apache-2.0, xxhash (library) is BSD-2-Clause, zstd is BSD-3-Clause OR GPL-2.0-only, lz4 is BSD-2-Clause, acl and attr are LGPL-2.1-or-later. Their source is an asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
