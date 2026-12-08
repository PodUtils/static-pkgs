# findutils

GNU findutils 4.11.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `find`, `xargs`, `locate`, `frcode` and the script `updatedb`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.11.0`, or
`4.11.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `findutils-RELEASE-linux-ARCH.tar.gz` | `./bin/find`, `./bin/xargs`, `./bin/locate`, `./bin/frcode`, `./bin/updatedb` |
| `findutils-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `findutils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream and its
signature.

## Features

On: all options of GNU find and xargs, `locate` and its database
(`/var/lib/locate/locatedb`). `updatedb` is a sh script: it runs `find`
and `frcode` of `/usr/bin` (`--findoptions` and `PATH` change the
search). Off: the translations (NLS), SELinux contexts (`-context`).

## Scripts

`./bin/updatedb` is a POSIX sh script of upstream (`#! /bin/sh`). It
needs `/bin/sh` and `/usr/bin/sort` on the host. It runs `find` and
`frcode` of `BINDIR` and `LIBEXECDIR` (default `/usr/bin`): set both to
the `bin` directory of the archive. `scripts.txt` of this directory
lists it (T-022). It is not a bare asset: a bare asset is a binary.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `0CF4E8D871593224842832B888DD9E08C5DDACB9` (James Youngman; the key is in `gnu-keyring.gpg` of ftp.gnu.org). It does not fetch git: git.savannah.gnu.org refuses the runners at times. It runs `configure` with `-static` and `make`, strips each program, checks that it is static, the version, and that `find` finds a file. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of `find`, `xargs` and `locate`, `find` by name, type and size, `xargs -0 -n 1`, the first line of `updatedb`, `find --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

GNU findutils is GPL-3.0-or-later; its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
