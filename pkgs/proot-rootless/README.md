# proot-rootless

PRoot 5.4.0-rootless.4 of rootless-containers, fully static with musl,
for a Linux host (amd64, arm64, i686, armv7, armv6). It is proot with
the persistent chown: under `-0`, a `chown` keeps the owner and group in
the extended attribute `user.rootlesscontainers` of the file (protobuf),
and `stat` gives them back; umoci writes the same attribute. Apptainer
(`pkgs/apptainer`) runs `proot -S / mksquashfs` in a build as a user, so
that each file of the image gets the owner of that attribute. It links
talloc 2.5.0 and protobuf-c 1.5.2, each built from its pinned tarball.

The version of upstream is `5.4.0-rootless.4`; `pkg.toml` writes it
`5.4.0.4`, because a version of static-pkgs has digits and dots only.
`proot-rootless -V` reports `5.4.0-rootless.4`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`5.4.0.4`, or `5.4.0.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `proot-rootless-RELEASE-linux-ARCH.tar.gz` | `./bin/proot-rootless` |
| `proot-rootless-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `proot-rootless-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `proot-rootless-5.4.0.4.tar.xz` (the
git archive of the commit of the tag; upstream publishes no source
tarball), `uthash-2.3.0.tar.xz` (the git archive of the submodule
`lib/uthash`), and the tarballs of talloc (with its signature) and
protobuf-c.

## Use

The program is `bin/proot-rootless`, so that it does not replace
`bin/proot` of `pkgs/proot` when both archives are in one PREFIX. Apptainer
looks for the name `proot` (`libexec/apptainer/bin`, then `PATH`). For
Apptainer, unpack the archive into the PREFIX of the archive of
Apptainer and make the link:

```sh
ln -sf ../../../bin/proot-rootless PREFIX/libexec/apptainer/bin/proot
```

A release of Apptainer after `1.6.0` has this link in its archive.

## Features

On: each option of PRoot 5.4.0 (`-r`, `-b`, `-w`, `-0`, `-q` for qemu,
`-k`, `-S`), the extensions kompat, fake_id0 with the persistent chown,
link2symlink and portmap, the loader of proot in the binary, the seccomp
acceleration of ptrace, the 32-bit loader on amd64. Off: the Python
extension (no swig), care (`pkgs/proot` has care of proot 5.5.0).

The hosts: the five hosts of `pkgs/proot` (the same code of the
architectures; PRoot 5.4.0 has no code for riscv64, ppc64le, s390x and
loongarch64).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks that the tag
`v5.4.0-rootless.4` of github.com/rootless-containers/PRoot is the
commit of `pkg.toml`, and writes its git archive as the source asset. It
puts uthash at `lib/uthash`, checks the tarball of talloc and its
signature by `9147A339719518EE9011BCB54793916113084025` (the Samba
Library Distribution Key) and builds the static libtalloc as
`pkgs/proot` does, and builds the static libprotobuf-c (no protoc-c)
from its tarball (SHA-256). It runs `make proot` with `-static` and
`VERSION=5.4.0-rootless.4`. It strips the program, checks that it is
static, its version, `-0`, and a chown under `-0` that stays in
`user.rootlesscontainers`. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `-V`, `-b` and `-0`, a chown under `-0`
(the owner in `user.rootlesscontainers`, the real owner unchanged),
`-V` in a `scratch` container, and `scripts/pkg.py linked`. A run needs
ptrace (not under qemu-user) and the chown needs user extended
attributes: else the check skips them and says why.

## Licence

PRoot is GPL-2.0-or-later; `src/rootlesscontainers/` is Apache-2.0;
`lib/uthash` is BSD-1-Clause. talloc is LGPL-3.0-or-later and
libprotobuf-c is BSD-2-Clause. The source of each is an asset. The
binary also links musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
