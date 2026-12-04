# patchelf

patchelf 0.19.3, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): it changes the interpreter, the rpath and the needed libraries of
an ELF file.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.19.3`, or
`0.19.3.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `patchelf-RELEASE-linux-ARCH.tar.gz` | `./bin/patchelf` |
| `patchelf-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `patchelf-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each option of patchelf (`--set-interpreter`, `--set-rpath`,
`--add-needed`, `--replace-needed`, `--remove-needed`, `--print-*`, ...)
for 32-bit and 64-bit ELF files of each machine. Off: nothing of note.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream publishes no signature), the tag `0.19.3` of github.com/NixOS/patchelf at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It runs `configure` with `-static` and `make` (C++ with `g++`), strips `patchelf`, checks that it is static, the version, and that it sets the rpath of a program of the build. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive, `check-static.sh` of podcrates, `--version`, `--set-rpath` and `--print-rpath` on a copy of a dynamic program of the host (when it has one), `patchelf --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

patchelf is GPL-3.0-or-later; its tarball is a source asset. The binary links libstdc++ of GCC. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
