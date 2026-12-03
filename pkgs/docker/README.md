# docker

Docker Engine 29.10.1, the static bundle of upstream, for a Linux host
(amd64, arm64, armv7, armv6, riscv64, ppc64le, s390x). A mirror: the
recipe pins the static binaries of download.docker.com by SHA-256
(`scripts/mirror.sh`).

## Assets

For each host ARCH and release RELEASE (`29.10.1`, or `29.10.1.N` for a
rebuild):

| Asset | Member or contents |
| --- | --- |
| `docker-RELEASE-linux-ARCH.tar.gz` | `./bin/docker`, `./bin/dockerd`, `./bin/docker-proxy`, `./bin/docker-init`, `./bin/containerd`, `./bin/containerd-shim-runc-v2`, `./bin/ctr`, `./bin/runc` |
| `BINARY-UNAME_M-Linux-full` | each binary as a bare asset |
| `docker-RELEASE-linux-ARCH.linked.txt` | each binary, its owner and its source asset |
| `docker-RELEASE-linux-ARCH.components.txt` | the asset of upstream and the source tarball, with their SHA-256 |

The source, one copy for all hosts: `docker-v29.10.1.tar.gz`, the
tarball of Moby at the tag `docker-v29.10.1`.

## Features

The binaries of the static bundle of upstream, with their versions:

| Binary | Part | Version |
| --- | --- | --- |
| `docker` | Docker CLI (docker/cli) | 29.10.1 |
| `dockerd`, `docker-proxy` | Moby | 29.10.1 |
| `docker-init` | tini | 0.19.0 |
| `containerd`, `containerd-shim-runc-v2`, `ctr` | containerd | 2.4.2 |
| `runc` | runc | 1.5.3 |

Put the files of `./bin` in one directory of `PATH` and start `dockerd`
as root (it starts `containerd`, `runc` and `docker-proxy` from `PATH`).
Each binary reports its version with `--version` (`containerd-shim-runc-v2`
with `-v`).

Hosts: the asset `armhf` of upstream is for ARMv7 with VFPv3 (the host
`armv7`); the asset `armel` is for ARMv5TE with soft float (the host
`armv6`). Upstream has no asset for i686.

## Build

`build.sh` runs `scripts/mirror.sh` in `alpine:3.24.4` (pinned by digest
in `pkg.toml`), as the recipe of soarpkgs 55c774a
(`binaries/docker/static.official.stable.yaml.disabled`) takes the
static bundle of download.docker.com.

1. It downloads the asset of the host and checks its SHA-256 (the
   values of `docker-29.10.1.tgz.sha256` of upstream). Upstream signs no
   file.
2. It checks that each binary is a static ELF, and writes the archive.
3. It downloads the source tarball of Moby, checks its SHA-256, and
   checks that the tag `docker-v29.10.1` is the commit of `pkg.toml`.

`check.sh` runs `scripts/mirror-check.sh`: the members of the archive,
`check-static.sh` of podcrates on each binary, the version 29.10.1 of
`docker`, `dockerd` and `docker-proxy` (`mirror.version-check`), the
same in a `scratch` container, and `scripts/pkg.py linked`. Then the
versions of containerd, ctr, containerd-shim-runc-v2, runc and tini, and
a test with no root: `containerd config default`, `runc spec
--rootless`, `docker-init` runs a command and gives its exit code, and
`docker`, `ctr` and `dockerd` list their commands and options.

## Licence

The Docker CLI, Moby, containerd and runc are Apache-2.0; tini is MIT.
The binaries link their Go modules; `dockerd` and `runc` link the
static glibc of the build of upstream, and `runc` links libseccomp, with
their licences. The source tarball of Moby is the source asset.

The recipe is of this repository (0BSD).
