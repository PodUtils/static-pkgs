# gdb

The GNU debugger gdb 18.1 and gdbserver, fully static with musl, for a
Linux host (each of `hosts` in `pkg.toml`). gdb knows each architecture of binutils-gdb
(`--enable-targets=all`) and has the TUI. It links GMP 6.3.0, MPFR
4.2.2, ncurses 6.6, expat 2.11.0, zlib 1.4, xz 5.8.4, zstd 1.6.0 and
xxhash 0.8.4, each built from its pinned source.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`18.1`, or
`18.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `gdb-RELEASE-linux-ARCH.tar.gz` | `./bin/gdb`, `./bin/gdbserver`, the script `./bin/gdb-add-index`, the data of gdb in `./share/gdb` |
| `gdb-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `gdb-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `gdb-18.1.tar.xz` of upstream and its
signature, the patch `gdb-18.1-s390x-gdb_fpregset_t.patch`, and the
source of each `[[dep]]` of `pkg.toml`.

The patch `patches/gdb-18.1-s390x-gdb_fpregset_t.patch` (by Andreas Arnez,
from Alpine aports) gives `s390-linux-nat.c` the types of `gregset.h`: with
musl, the link of gdb on s390x stops with an undefined reference to
`fill_fpregset` (the patch tells how to reproduce the fault).

## Use

gdb reads its data (the system calls, the XML target descriptions, the
system gdbinit) in `/usr/share/gdb`. Put `share/gdb` there, or give the
directory: `gdb --data-directory=share/gdb`. The terminal entries of
common terminals are in the binary (the fallbacks of ncurses), so the
TUI (`gdb -tui`) works on a host with no terminfo database.

## Features

On: each target architecture (aarch64, arm, riscv, x86, mips, powerpc,
s390, loongarch and the others; native debug of the host and remote
debug of each), the TUI with ncurses, the readline of the tree, MPFR (the
floats of the target, such as the 128-bit `long double` of aarch64),
expat (XML target descriptions and memory maps), lzma (MiniDebugInfo),
zlib and zstd (compressed debug sections), xxhash, threads,
gdbserver. Off: Python and Guile (each needs a static interpreter),
babeltrace, debuginfod (it needs libcurl), source-highlight, libipt,
AMD dbgapi, the simulators (`--disable-sim`), the in-process agent
(`libinproctrace.so` is a shared library), NLS.

## Scripts

`./bin/gdb-add-index` is a POSIX sh script of upstream (`#!/bin/sh`).
It needs `/bin/sh`, and `gdb`, `objcopy` and `readelf` on the `PATH` (the
packages `gdb` and `binutils`). `scripts.txt` of this directory lists it
(T-022). It is not a bare asset: a bare asset is a binary.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball and its signature by `F40ADB902B24264AA42E50BF92EDB04BFF325CF3`
(Joel Brobecker, the release manager of gdb; the key comes from
keyserver.ubuntu.com), the tag `gdb-18.1-release` of
sourceware.org/git/binutils-gdb.git at the commit of `pkg.toml`, and that
each file of the commit in the tarball has the same bytes. Two files
differ, and `TREE_DIFF_OK` names them: `src-release.sh` takes texinfo
out of `host_tools` in `configure.ac` and writes the version in
`djunpack.bat`. The build checks and builds each `[[dep]]` (the pins and
keys of `pkgs/libarchive`, `pkgs/gawk`, `pkgs/bash` and `pkgs/rsync`).
It runs `configure` in `/work/build` with `LIBS` (the static ncursesw
and tinfow) and `LDFLAGS` (`-static`) in the environment (the top
configure does not give them to the configure of each directory), and
`make all-gdb all-gdbserver`. gdb links with libtool, which takes
`-static` as "the static libtool libraries" only: the build links gdb
again with `-all-static`. It strips each program, checks that it is
static, the versions, `print 1+1`, and the features of `show
configuration`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the files of the archive,
`check-static.sh` of podcrates, `--version` of gdb and gdbserver, `print
1+1`, a 128-bit `long double` of aarch64 (MPFR), the architectures
aarch64 and riscv, a read of an ELF file; when the host lets a process
trace its child, gdb starts gdbserver and stops at its first
instruction; `gdb --version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

gdb and gdbserver are GPL-3.0-or-later; bfd, opcodes, libiberty,
readline and the other parts of the tree are GPL or LGPL. GMP is
LGPL-3.0-or-later OR GPL-2.0-or-later, MPFR is LGPL-3.0-or-later, ncurses
is X11-distribute-modifications-variant, expat is MIT, zlib is Zlib,
liblzma is 0BSD, zstd is BSD-3-Clause OR GPL-2.0-only, xxhash is
BSD-2-Clause. The source of each is an asset. The binaries also link
musl (MIT) and the runtime of GCC with libstdc++: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
