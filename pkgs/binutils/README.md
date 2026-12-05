# binutils

GNU Binutils 2.47, fully static with musl, for a Linux host (each of `hosts`
in `pkg.toml`): `addr2line`, `ar`, `as`, `c++filt`, `elfedit`, `gprof`, `ld`
(and the link `ld.bfd`), `nm`, `objcopy`, `objdump`, `ranlib`,
`readelf`, `size`, `strings` and `strip`. They link zlib 1.4, zstd 1.6.0
and jansson 2.15.1, each built from its pinned tarball of upstream.
`c++filt` has no bare asset (GitHub changes `+` in the name of an asset
to `.`): it is in the archive only.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.47`, or
`2.47.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `binutils-RELEASE-linux-ARCH.tar.gz` | `./bin/addr2line`, `./bin/ar`, `./bin/as`, `./bin/c++filt`, `./bin/elfedit`, `./bin/gprof`, `./bin/ld`, `./bin/nm`, `./bin/objcopy`, `./bin/objdump`, `./bin/ranlib`, `./bin/readelf`, `./bin/size`, `./bin/strings`, `./bin/strip`, `./bin/ld.bfd` |
| `binutils-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `binutils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, zstd, jansson).

## Features

On: each target of BFD (`--enable-targets=all`: `objdump`, `nm`,
`objcopy`, `readelf` and `ld` read and write the formats of other
machines, PE and Mach-O too), 64-bit BFD, deterministic archives (`ar`
writes no time, owner or mode), compressed debug sections (zlib and
zstd), `ld --package-metadata` (jansson). `as` and `ld` make code for
the machine of the host (the target `x86_64-pc-linux-musl` or
`aarch64-unknown-linux-musl`); `ld` has no default C library paths of
the host: give them with `-L` or use it from a compiler driver.
Off: plugins (`ld -plugin`, LTO with `ar` and `nm`: a static program
cannot load a shared object), gprofng (C++ with shared libraries),
libctf, debuginfod, NLS. No gold (upstream removed it).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `3A24BC1E8FB409FA9F14371813FCEF89DD9E3C4F` (Nick Clifton, the chief maintainer of Binutils; the key is in https://ftp.gnu.org/gnu/gnu-keyring.gpg), the tag `binutils-2_47` of sourceware.org/git/binutils-gdb.git at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball (but `configure.ac`: the release script removes `texinfo` from `host_tools`). It builds zlib, zstd and jansson, runs `configure` and `make` with `-all-static`, strips each program, checks that it is static, the version, the targets and `readelf`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, `as`, `nm`, `readelf`, `objdump`, `objcopy`, `ar`, `ranlib`, `size`, `strings`, `ld -r`, `strip` and `c++filt` on a data object, the targets of `objdump`, `objdump --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU Binutils is GPL-3.0-or-later (libiberty is LGPL-2.1-or-later); zlib is Zlib; zstd is BSD-3-Clause OR GPL-2.0-only; jansson is MIT. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
