# criu

CRIU 4.3.1 (Checkpoint/Restore In Userspace), fully static with musl,
for a Linux host (amd64, arm64, armv7, armv6, riscv64): `criu`. criu writes the state of a running
process tree to image files (`criu dump`) and starts the process tree
again from them (`criu restore`).

## Why it is here

GitHub #42 asks for it as a research step: a checkpoint and a restore
of a User-Mode Linux machine in seccomp mode. criu cannot dump a task
that a tracer controls (ptrace), thus a UML machine in ptrace mode is
not a candidate.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`4.3.1`, or `4.3.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `criu-RELEASE-linux-ARCH.tar.gz` | `./bin/criu` |
| `criu-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `criu-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the archive of the tag of upstream,
and the tarball of each `[[dep]]` (with its signature when upstream
signs it).

## Hosts

No i686: the x86 port of criu is x86_64 only (`-DCONFIG_X86_64`; the
build of compel stops at the 64-bit shifts and the register `r11` of
its parasite code). A 64-bit kernel runs the amd64 asset.

No ppc64le: the ppc64 port of compel needs the types of the ucontext of
glibc (`NFPREG`, `NVRREG`, `__vector128`), and `sys/user.h` of musl
declares `elf_vrreg_t` with another type than `asm/elf.h` of the kernel.
Before that, the macro `__always_inline` of `include/common/compiler.h`
expands to the unknown attribute `__always_inline` with musl (glibc
defines the macro in `sys/cdefs.h`). criu has no port for big-endian
ppc64.

No s390x: `compel/arch/s390` declares `__vector128` again (the kernel
header `asm/types.h` declares it) and uses `_sigregs`, which the
`signal.h` of glibc gives and the one of musl does not.

No loongarch64: `compel/arch/loongarch64` declares `struct ucontext`,
which `bits/signal.h` of musl declares already.

The ports of compel to musl for these hosts are not in this recipe: no
consumer asks for them.

armv6 and armv7: criu links as a static program with no PIE
(`-static -no-pie`). The static-pie link stops at "read-only segment has
dynamic relocations".

## Run time

* `criu dump` and `criu restore` need root, or `CAP_SYS_ADMIN`,
  `CAP_SYS_PTRACE` and the other capabilities of `criu(8)`
  ("Non-root"; `criu --unprivileged` with `CAP_CHECKPOINT_RESTORE`
  does a subset). The binary has no setuid bit and no file
  capabilities.
* The kernel must have the features of `criu check` (CONFIG_CHECKPOINT_RESTORE,
  the soft-dirty bits for `--track-mem`, and others). An AppArmor or
  seccomp profile of a sandbox can refuse `ptrace`, `/proc/PID/map_files`
  or `clone3` with a set TID: then `criu dump` fails.
* `/proc` must be mounted. criu needs no other file at run time.
* The network lock of `criu dump --tcp-established` runs the program
  `iptables-restore` of the host (the default `NETWORK_LOCK_IPTABLES`).
  This build has no libnftables.

## Features

On: dump, restore, pre-dump, `check`, page server, lazy pages
(`lazy-pages`, userfaultfd), the TCP repair (soccr), the network
namespaces (libnl), the compression of the images with LZ4
(`--compress`), `--version`.
Off: TLS of the page server (GnuTLS), `setproctitle` (libbsd), the
nftables network lock (libnftables), SELinux labels, BPF maps (libbpf),
the AMD GPU and CUDA plugins, `crit` (Python), `libcriu`. A static
program cannot load a plugin (`dlopen`): criu runs with no plugins.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
archive of the tag `v4.3.1` of github.com/checkpoint-restore/criu, that
the tag is the commit of `pkg.toml`, and that each file of the commit has
the same bytes in the archive. Upstream signs no tag and no tarball. It
builds protobuf-c, libnl (signature of Thomas Haller), libnet, libcap
(signature of Andrew G. Morgan), libuuid of util-linux (signature of
Karel Zak) and LZ4 as static libraries, then `make criu` with `-static`.
`protoc` and `protoc-gen-c` of Alpine write the C code of the image
schemas; they are tools of the build, not inputs of the link. The
compiler gets `-D_LARGEFILE64_SOURCE`: musl 1.2.4 and later give the
names `off64_t` and `struct rlimit64` of criu only with it. The build
strips the program, checks that it is static and the version. It writes
`linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `criu --version` on the host and in a
`scratch` container. As root (or with `sudo -n`) on a native host, it
records the output of `criu check` and `criu check --all` (a missing
feature of the kernel is not a fault; a crash is), then dumps a sleeping
process and restores it. When the kernel or the runner refuses the dump,
the check records the end of `dump.log` and skips the restore. Under
qemu-user (no ptrace) it skips these steps. Then `scripts/pkg.py linked`.

## Licence

criu is GPL-2.0-only; the files in `lib/` are LGPL-2.1-only, and the
image schemas in `images/` are MIT. libnl is LGPL-2.1-only; libnet,
libprotobuf-c and LZ4 are BSD-2-Clause; libcap is BSD-3-Clause OR
GPL-2.0-only; libuuid is BSD-3-Clause. Their sources are source assets.
The binary also links musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
