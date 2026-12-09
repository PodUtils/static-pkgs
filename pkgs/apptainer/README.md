# apptainer

Apptainer 1.6.0, the container runtime of HPC (SIF images), fully static
with musl, for a Linux host (each of `hosts` in `pkg.toml`). The build
has no setuid program, and the tree is relocatable: unpack the archive
into any directory PREFIX and run `PREFIX/bin/apptainer`. The archive
holds `apptainer`, its `starter`, the CNI plugins of `--net` (built from
the vendored module github.com/containernetworking/plugins), and the
configuration. Upstream publishes no static binary.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`1.6.0`, or `1.6.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `apptainer-RELEASE-linux-ARCH.tar.gz` | the tree of PREFIX: `./bin/apptainer`, `./bin/singularity` (a link), `./bin/run-singularity`, `./libexec/apptainer/bin/starter`, `./libexec/apptainer/cni/*`, `./etc/apptainer/*`, `./var/apptainer/mnt/session`, `./share/man`, `./share/bash-completion`, and the links of the helpers in `./libexec/apptainer/bin` |
| `apptainer-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, each Go module, its owner and its source asset |
| `apptainer-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `apptainer-1.6.0.tar.gz` (the commit
with `vendor/`), the patch `apptainer-1.6.0-fuse2fs-offset.patch`, and
`libseccomp-2.6.2.tar.gz` with its signature.

The bare asset `apptainer-UNAME_M-Linux-full` is `./bin/apptainer` alone:
it finds no `starter` and no configuration. Use the archive.

## Install

Unpack the archive of Apptainer and the archive of each helper into the
same directory PREFIX (`/usr/local` or any other directory):

```sh
for a in apptainer squashfuse e2fsprogs fuse-overlayfs gocryptfs squashfs-tools archivemount \
    proot-rootless; do
    tar -xzf "$a"-RELEASE-linux-ARCH.tar.gz -C PREFIX
done
PREFIX/bin/apptainer exec image.sif cat /etc/os-release
```

Apptainer looks for a helper first in `PREFIX/libexec/apptainer/bin`,
then in `PATH`, then in the directories of `binary path` of
`PREFIX/etc/apptainer/apptainer.conf`. The archive has the relative link
`libexec/apptainer/bin/NAME -> ../../../bin/NAME` for each helper of
static-pkgs (from the release `1.6.0.1`: `proot -> ../../../bin/proot-rootless`
and `archivemount`; the release `1.6.0` links `proot -> ../../../bin/proot`
and has no link `archivemount`). When the helper is not in PREFIX, the link finds no file and
Apptainer uses the helper of `PATH`.

| Helper | Package of static-pkgs | Use in Apptainer |
| --- | --- | --- |
| `squashfuse_ll`, `squashfuse` | `squashfuse` | mount a SIF or squashfs image as a user |
| `fuse2fs` | `e2fsprogs` (from `1.47.4.2`) | mount an ext3 image or an overlay partition of a SIF as a user |
| `fuse-overlayfs` | `fuse-overlayfs` | the writable overlay of a user |
| `gocryptfs` | `gocryptfs` | an encrypted SIF image of a user |
| `mksquashfs`, `unsquashfs` | `squashfs-tools` | `apptainer build`, the extraction of an image |
| `archivemount` | `archivemount` (from `1.6.0.1`) | mount an archive file as an image as a user |
| `proot` (the program `proot-rootless`) | `proot-rootless` (from `1.6.0.1`; `1.6.0`: `proot`) | `apptainer build` of a user: the owners of `user.rootlesscontainers` (umoci) |
| `newuidmap`, `newgidmap` | `shadow` | `--fakeroot` with `/etc/subuid` and `/etc/subgid` |
| `cryptsetup` | `cryptsetup` | an encrypted SIF image of root |

`newuidmap` and `newgidmap` work only when they are setuid root (or
have the file capabilities `cap_setuid` and `cap_setgid`). The archive
has no link for them: Apptainer uses the programs of the host in `PATH`.
To use those of static-pkgs, install them as root:

```sh
install -o root -g root -m 4755 bin/newuidmap bin/newgidmap /usr/bin/
```

Each user needs an entry in `/etc/passwd` of the host: `apptainer` stops
with no entry for the user, also for `--version`. A run as root writes
in `PREFIX/var/apptainer/mnt/session`.

## Features

On: each command of Apptainer 1.6.0 in the mode with no setuid (user
namespaces): `exec`, `run`, `shell`, `instance`, `build` (from a
definition file, a sandbox, `docker://`, `oras://`, `library://`),
`pull`, `push`, `sign` and `verify` (OpenPGP of Go), `overlay`,
`--fakeroot`, `--net` with the CNI plugins, `oci` (the OCI engine of
Apptainer in `starter`: it runs no runc, crun or conmon), seccomp
(libseccomp), the cgroups of systemd and cgroupfs, `--nv` and `--rocm`
(they need the libraries of the host). The relocation: `apptainer` and
`starter` find PREFIX from the path of their program
(`internal/pkg/buildcfg`).

Off:

* The setuid mode (`starter-suid`, `--with-suid`): a setuid tree cannot
  relocate, and a release has no setuid file.
* libsubid (`--without-libsubid`): Apptainer reads `/etc/subuid` and
  `/etc/subgid` itself.
* `offsetpreload.so` (a shared library for `LD_PRELOAD`): the patch
  gives the offset of an ext3 partition of a SIF image to `fuse2fs` with
  its option `offset=` in its place.
* `fakeroot` of Debian (the command mode of `--fakeroot` with no
  `/etc/subuid`): `libfakeroot` is a shared library for `LD_PRELOAD` and
  cannot be static. Apptainer then uses the root-mapped user namespace.
* `fuse-archive` and `ratarmount` (an archive file as an image): no
  package of static-pkgs; `archivemount` (`pkgs/archivemount`) does it.
* `slirp4netns` (`pkgs/slirp4netns`): Apptainer does not run it. A
  consumer can run it for the network of a user namespace.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball of Apptainer, the tag `v1.6.0` at the commit of `pkg.toml`, and
that each file of the commit has the same bytes in the tarball. It
applies the patch, checks the tarball of libseccomp and its signature by
`47A68FCE37C7D7024FD65E11356CE62C2B524099` (Tom Hromatka), and builds
the static libseccomp. It runs `mconfig --without-suid
--without-libsubid --prefix=/usr/local` and `make` with the Go of
Alpine, the vendored modules, cgo and `-extldflags -static-pie`
(`-static` on ppc64le, where the Makefile of Apptainer builds no PIE).
`gowrap.sh` is the `go` command of the Makefile: it gives each link
`-tmpdir` and a map of GNU ld, and the version of the CNI plugins
(`-X ...buildversion.BuildVersion`). The build adds the links of the
helpers, strips each program, checks that it is static, the version of
`apptainer` and of each CNI plugin, and `PREFIX=/usr/local` of
`apptainer buildcfg`. It writes `linked.txt` from the maps of GNU ld
(the objects of Go are of the package) and each Go module of `go
version -m` (each must be in `vendor/modules.txt`).

`check.sh` runs after the build: `check-static.sh` of podcrates on each
program, the files and links of the tree, `apptainer --version`, the
version of each CNI plugin, the paths of `apptainer buildcfg` in the
directory of the check (the relocation), `apptainer exec` of a sandbox
(a directory with a static program) as the user and as root, `apptainer
build` of a SIF image and its `exec` as root when `mksquashfs` is in
`PATH`, a CNI plugin in a `scratch` container, and `scripts/pkg.py
linked`. A run skips with its cause: qemu-user (no namespaces), a host
that refuses a user namespace, a root with fewer capabilities than the
full set, or no root and no sudo. `starter` reports no version: it is
the internal program of `apptainer`, of the same build.

## Hosts

Go and cgo build each of the nine hosts. The Makefile of Apptainer
builds no PIE on ppc64le (upstream issue 5762 of Singularity). Upstream
tests amd64 and arm64 only. A dry run of `release.yml` proves the other
hosts.

## Licence

Apptainer is BSD-3-Clause (`LICENSE.md`; `LICENSE_THIRD_PARTY.md` gives
the notices of the parts from other projects). The vendored Go modules
are Apache-2.0, BSD-2-Clause, BSD-3-Clause, MIT, MPL-2.0, ISC and
Unlicense (`LICENSE_DEPENDENCIES.md`, `vendor/*/LICENSE` of the source
asset); the CNI plugins are Apache-2.0. libseccomp is LGPL-2.1-only. The
Go standard library is BSD-3-Clause. The source of each part is an
asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016. `patches/apptainer-1.6.0-fuse2fs-offset.patch` is of this
repository; it changes files of Apptainer (BSD-3-Clause).
