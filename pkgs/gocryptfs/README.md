# gocryptfs

gocryptfs 2.7.0, an encrypted overlay file system in user space (FUSE),
fully static (Go with `CGO_ENABLED=0`), for a Linux host (each of
`hosts` in `pkg.toml`): `gocryptfs` and `gocryptfs-xray` (it shows the
headers of an encrypted file and decrypts the master key). Apptainer
(`pkgs/apptainer`) runs `gocryptfs` to mount an encrypted SIF image as a
user that is not root. Upstream publishes static binaries for amd64 and
arm64 only.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`2.7.0`, or `2.7.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `gocryptfs-RELEASE-linux-ARCH.tar.gz` | `./bin/gocryptfs`, `./bin/gocryptfs-xray` |
| `gocryptfs-RELEASE-linux-ARCH.linked.txt` | each Go module of the links (`go version -m`), its owner and its source asset |
| `gocryptfs-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `gocryptfs_v2.7.0_src-deps.tar.gz`
(the commit with `vendor/`) and its signature `.asc`.

## Use

```sh
gocryptfs -init CIPHERDIR
gocryptfs CIPHERDIR MOUNTPOINT
```

A user that is not root mounts with `fusermount3` of the package `fuse3`
or `fusermount` of the package `fuse` (setuid root, in `PATH`). In a
user namespace with `/dev/fuse` (as Apptainer runs it), gocryptfs mounts
with no helper. For Apptainer, unpack the archive into the PREFIX of the
archive of Apptainer: the link `libexec/apptainer/bin/gocryptfs` of
Apptainer then finds `bin/gocryptfs`.

## Features

On: each option of gocryptfs 2.7.0 (forward and `-reverse` mode, AES-GCM,
AES-SIV, XChaCha20-Poly1305, `-fido2` with an external
`fido2-assert`, `-extpass`, `-ctlsock`, `-fsck`). The cryptography is the
code of Go (tag `without_openssl`): OpenSSL needs cgo. Off: the
OpenSSL backend of AES-GCM (slower on a CPU with no AES instructions
only).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball `src-deps` and its signature by
`FFF3E01444FED7C316A3545A895F5BC123A02740` (Jakob Unterwurzacher; the
key comes from keys.openpgp.org), the tag `v2.7.0` at the commit of
`pkg.toml`, and that each file of the commit has the same bytes in the
tarball. It runs `go build` of `.` and `./gocryptfs-xray` with the Go of
Alpine, `-mod=vendor`, `CGO_ENABLED=0`, `-trimpath`, the tag
`without_openssl` and the version values of `build.bash` of upstream.
It checks that the programs are static, their version, and `-init` of a
new directory. It writes `linked.txt` from `go version -m`: each module
must be in `vendor/modules.txt`.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-version` of each program, `-init` and
`-info`, `gocryptfs-xray -dumpmasterkey`, `gocryptfs -version` in a
`scratch` container, and `scripts/pkg.py linked`. A mount needs
`/dev/fuse` and the right to mount, so the check runs no mount.

## Licence

gocryptfs is MIT. The vendored Go modules are BSD-3-Clause, Apache-2.0,
MIT and BSD-2-Clause (`vendor/*/LICENSE` of the source asset); the Go
standard library is BSD-3-Clause.

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
