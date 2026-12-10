# pkgconf

pkgconf 3.0.11, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64):
`pkgconf` and the link `pkg-config`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.0.11`, or
`3.0.11.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `pkgconf-RELEASE-linux-ARCH.tar.gz` | `./bin/pkgconf`, `./bin/pkg-config` |
| `pkgconf-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `pkgconf-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: each option of pkgconf and pkg-config, `--static`, the search path of
a usual Linux host (`/usr/local/lib/pkgconfig`,
`/usr/local/share/pkgconfig`, `/usr/lib/pkgconfig`,
`/usr/share/pkgconfig`; `PKG_CONFIG_PATH` and `PKG_CONFIG_LIBDIR` change
it). Off: nothing of note.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball (upstream publishes no signature of 3.0.11), the tag `pkgconf-3.0.11` of github.com/pkgconf/pkgconf at the commit of `pkg.toml` with a good SSH signature of the tagger Ariadne Conill (`git verify-tag` with `keys/allowed_signers`), and that each file of the commit has the same bytes in the tarball. It runs `configure --disable-shared` and `make` with `-all-static`, strips `pkgconf`, checks that it is static, the version, and the flags of a `.pc` file. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of both names, `--cflags --libs`, `--static`, `--atleast-version`, `pkgconf --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

pkgconf is ISC; its tarball is a source asset. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
