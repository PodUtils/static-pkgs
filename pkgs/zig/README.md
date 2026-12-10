# zig

Zig 0.17.1, the Zig compiler and C/C++ toolchain (`zig build`,
`zig build-exe`, `zig cc`, `zig c++`, `zig ar`), for a Linux host
(amd64, arm64, i686, armv7, riscv64, ppc64le, s390x). A mirror: the
recipe pins the static binary and the `lib/` directory of the release of
upstream by SHA-256 and by the minisign signature of upstream
(`scripts/mirror.sh`).

## Assets

For each host ARCH and release RELEASE (`0.17.1`, or `0.17.1.N` for a
rebuild):

| Asset | Member or contents |
| --- | --- |
| `zig-RELEASE-linux-ARCH.tar.gz` | `./bin/zig`, `./lib/zig/` (the `lib/` of upstream: the standard library, the sources and headers of the libc of each target, libc++, compiler-rt), `./share/doc/zig/LICENSE` |
| `zig-UNAME_M-Linux-full` | the bare binary (it needs a `lib/zig/` beside it: use the archive) |
| `zig-RELEASE-linux-ARCH.linked.txt` | the binary, its owner and its source asset |
| `zig-RELEASE-linux-ARCH.components.txt` | the asset of upstream and the source tarball, with their SHA-256 |

The source, one copy for all hosts: `zig-0.17.1.tar.xz`, the source
tarball of the release of upstream.

## Features

Each feature of the release of upstream: the compiler of Zig with LLVM,
Clang and LLD in one static binary, and the libc of each target in
`lib/zig` (`zig cc -target aarch64-linux-musl` cross-compiles with no
other tool). zig finds `lib/zig` from the path of its binary
(`PREFIX/bin/zig`, `PREFIX/lib/zig/std`): unpack the archive into one
directory and run `./bin/zig`. `zig version` reports the version.

Hosts: the asset `arm` of upstream is for ARMv7 with VFPv3 (the ELF
attributes of the binary): the host `armv7` uses it, and `armv6` has no
asset. The asset `x86` is for the host `i686`. Upstream also ships
loongarch64: the hosts of this repository do not have it.

## Build

`build.sh` runs `scripts/mirror.sh` in `alpine:3.24.4` (pinned by digest
in `pkg.toml`). soarpkgs 55c774a has no recipe of zig: the source is the
official upstream (ziglang.org/download).

1. It downloads the asset of the host, checks its SHA-256 (the values of
   `index.json` of ziglang.org) and its minisign signature
   (`ASSET.minisig`) by the key of upstream (`keys/minisign.pub`).
2. It checks that the binary is a static ELF, copies `lib/` to
   `./lib/zig` and `LICENSE` to `./share/doc/zig/LICENSE`
   (`mirror.extra`), and writes the archive.
3. It downloads the source tarball, checks its SHA-256 and its minisign
   signature, and checks that the tag `0.17.1` of codeberg.org/ziglang/zig
   is the commit of `pkg.toml` and has a good SSH signature of the
   tagger Alex Rønne Petersen (`git verify-tag` with
   `keys/allowed_signers`).

`check.sh` runs `scripts/mirror-check.sh`: the members of the archive
(`./bin/zig`, and the trees of `mirror.extra`), `check-static.sh` of
podcrates, `zig version`, the same in a `scratch` container, and
`scripts/pkg.py linked`. Then `zig env` gives the `lib/zig` of the
archive, `zig cc` and `zig build-exe` make programs that run, and
`zig cc -c` compiles for x86_64, aarch64, riscv64, powerpc64le, s390x,
arm and x86 (readelf gives the machine of each object).

## Licence

Zig is MIT (`LICENSE`). `lib/zig` holds sources and headers with their
licences: musl (MIT), glibc (LGPL-2.1-or-later), mingw-w64, wasi-libc,
libc++, libunwind and compiler-rt (Apache-2.0 WITH LLVM-exception). The
binary links LLVM, Clang and LLD (Apache-2.0 WITH LLVM-exception). The
source tarball is the source asset.

The recipe is of this repository (0BSD).
