# strace

strace 7.3, the tracer of system calls and signals, fully static with
musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`7.3`, or
`7.3.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `strace-RELEASE-linux-ARCH.tar.gz` | `./bin/strace` |
| `strace-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `strace-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: the decoders of each system call, `ioctl` and netlink message of the
architecture, `-f`, `-c`, `-e` filters, `--seccomp-bpf`, `-y` and `-yy`
(paths and sockets), `--kvm`. Off: the personalities of other ABIs
(`mpers`: musl has no multilib), the stack traces of `-k` (libunwind or
libdw of elfutils), SELinux contexts.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `7BECFE3AF7B280BB52FF77F104BA4521C996DDE1` (Dmitry V. Levin, the maintainer; a subkey signs; the key comes from keyserver.ubuntu.com), the tag `v7.3` at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `configure --enable-mpers=no` with `-static` and `make`, strips `strace`, checks that it is static, the version, and a trace of the open of a file. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `-V`, a trace of the open of a file and `strace -c` when the host allows ptrace, `strace -V` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

strace is LGPL-2.1-or-later; its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
