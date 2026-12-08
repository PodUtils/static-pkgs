# moreutils

moreutils 0.70, the C tools only, fully static with musl, for a Linux
host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `errno`, `ifdata`, `ifne`, `isutf8`, `lckdo`,
`mispipe`, `parallel`, `pee` and `sponge`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.70`, or
`0.70.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `moreutils-RELEASE-linux-ARCH.tar.gz` | `./bin/errno`, `./bin/ifdata`, `./bin/ifne`, `./bin/isutf8`, `./bin/lckdo`, `./bin/mispipe`, `./bin/parallel`, `./bin/pee`, `./bin/sponge` |
| `moreutils-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `moreutils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `moreutils-0.70.tar.xz` (the git
archive of the commit of the signed tag `0.70`) and the patches
`moreutils-0.70-version.patch` and `moreutils-0.70-parallel-drain.patch`.

## Features

On: each C tool of moreutils. `--version` as the one argument of each
tool (a patch of this recipe: `patches/moreutils-0.70-version.patch`):
the tool prints `NAME (moreutils) 0.70` and exits 0.

`parallel` writes all the output of each job (a patch of this recipe:
`patches/moreutils-0.70-parallel-drain.patch`, T-023, GitHub #23). In
upstream 0.70, the parent kills the processes that forward the output
of the jobs before they read all the data in the pipes: `parallel echo
-- a b` lost output in 31 and 55 of 200 runs on amd64. With the patch,
the parent closes the pipes and waits for the forward processes. The
header of the patch has the reproducer. Run it again on each upgrade of
upstream.

Off: the Perl tools `chronic`, `combine`, `ts`, `vidir`, `vipe` and
`zrun`. They are scripts for `perl`, not programs: a static binary of
them is not possible. Use the scripts of upstream with a `perl` of the
host. The manual pages are not in the archive (they need docbook-xsl).
`parallel` of moreutils is not GNU parallel.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`.

1. It fetches the tag `0.70` of github.com/pgdr/moreutils, a mirror of
   git.joeyh.name/git/moreutils.git (the host of upstream serves git by
   the dumb HTTP protocol only, with no shallow fetch). The mirror has
   the same tag object and commit as upstream. The build checks that the
   tag is the commit of `pkg.toml`, and the signature of the tag object
   by the key of Joey Hess, the author (`keys/`). The source asset is the
   git archive of the commit. Upstream publishes no release tarball.
2. It applies the patches, and runs `make` for each object, then `make` for
   each tool with `-static`. GNU ld writes the map of each link.
3. It strips the tools, checks that they are static, the version of each
   tool, and `pee`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each tool, a small task
for each tool (`sponge`, `ifne`, `isutf8`, `mispipe`, `errno`,
`parallel`, `lckdo`, `pee`, `ifdata -e lo`), 60 runs of `parallel echo
-- a b` and 30 runs of `parallel` with delayed output on stdout and
stderr (T-023), `sponge --version` in a
`scratch` container, and `scripts/pkg.py linked`.

## Licence

moreutils is GPL-2.0-or-later (`COPYING` and `debian/copyright` of the
source). `sponge.c` and `parallel.c` are GPL-2.0-only, `mispipe.c` is
GPL-2.0-or-later OR MIT, `is_utf8/` (`isutf8`) is BSD-2-Clause, and
`lckdo.c` is public domain. The git archive and the patches are source
assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh`,
`scripts/pkglib2.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
