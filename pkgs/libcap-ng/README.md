# libcap-ng

The tools of libcap-ng 1.0, fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `pscap`, `netcap`, `filecap` and `captest`. Each tool
holds the library libcap-ng.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.0`, or
`1.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `libcap-ng-RELEASE-linux-ARCH.tar.gz` | `./bin/pscap`, `./bin/netcap`, `./bin/filecap`, `./bin/captest` |
| `libcap-ng-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `libcap-ng-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: the advanced mode of `netcap` (`--advanced`, with sock_diag),
`captest` (upstream marks it deprecated), `--version` (a patch of this
recipe: `patches/libcap-ng-1.0-version.patch`).
Off: `cap-audit` (it needs libbpf, clang and a BPF object of the
kernel), the Python binding, the shared library.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `v1.0` of github.com/stevegrubb/libcap-ng and checks that it is the commit of `pkg.toml` (the pin of the `[[dep]]` libcap-ng of pkgs/util-linux). The source asset is the git archive of that commit; upstream publishes no tarball of 1.0. It applies the patch, runs `autoreconf`, `configure` and `make` with `-all-static`, strips each tool, checks that it is static, the version and `captest`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each tool, `captest --text`, `pscap -a`, `netcap`, `filecap` on a directory, `pscap --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

The tools of libcap-ng are GPL-2.0-or-later; the library is LGPL-2.1-or-later. The git archive and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
