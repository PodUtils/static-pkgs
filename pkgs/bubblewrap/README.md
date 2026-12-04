# bubblewrap

bubblewrap 0.13.1 (`bwrap`), the sandbox of unprivileged user
namespaces, fully static with musl, for a Linux host (each of `hosts` in `pkg.toml`). It
links libcap 2.78, built from its signed tarball. The build has no
SELinux support.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.13.1`, or
`0.13.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `bwrap-RELEASE-linux-ARCH.tar.gz` | `./bin/bwrap` |
| `bubblewrap-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `bubblewrap-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `bubblewrap-0.13.1.tar.xz` | the release tarball of upstream |
| `libcap-2.78.tar.xz` | the release tarball of libcap |
| `libcap-2.78.tar.sign` | the signature of the tar in `libcap-2.78.tar.xz` |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `make`, `musl-dev`,
   `linux-headers`, `meson`, `samurai` and `pkgconf`. The Alpine packages
   are not pinned: `components.txt` records them.
2. It downloads the tarball of bubblewrap and checks the SHA-256 of
   `pkg.toml` (the digest of the asset of the GitHub release). Upstream
   signs no tarball.
3. It fetches the tag `v0.13.1`, checks that it is the commit
   `362936aea0d5c6e70f7af75d2d44b5a914cb4ba2`, and checks that each file
   of the commit has the same bytes in the tarball.
4. It downloads the tarball of libcap and the signature. It checks the
   SHA-256 of `pkg.toml` and the signature of the tar by
   `38A644698C69787344E954CE29EE848AE2CCF3F4` (`keys/`), the key of
   Andrew G. Morgan, the maintainer of libcap. The key comes from
   `keys/29EE848AE2CCF3F4.asc` of
   <https://git.kernel.org/pub/scm/docs/kernel/pgpkeys.git>.
5. It runs `make install-static-cap` of libcap with `SHARED=no`: the
   static `libcap.a` and `libcap.pc` go to `/work/deps/libcap`.
6. It runs `meson setup` with `--prefer-static`, `-Dselinux=disabled`,
   `-Dman=disabled`, `-Dtests=false` and the link arguments `-static`,
   and `meson compile`.
7. It strips `bwrap`, checks that it is static and that it reports
   `bubblewrap 0.13.1`, and writes the archive.
8. It reads the map that GNU ld writes for the link of `bwrap`
   (`scripts/link-inputs.py`), and writes `linked.txt`.

`scripts/pkg.py env` gives no signature and no signer of a `[[dep]]`:
`build.sh` reads them from `pkg.toml` with `tomllib`.

`check.sh` runs on the runner after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, `bwrap --version` in a
sandbox of new namespaces with an empty root (a host that refuses user
namespaces skips this step with a message), `--version` in a `scratch`
container with no network (`docker import` of the archive; the step is
skipped with a message when there is no `docker` command), and
`scripts/pkg.py linked` on `linked.txt`.

## Licence

bubblewrap is LGPL-2.0-or-later (`COPYING` of the source). libcap is
BSD-3-Clause OR GPL-2.0-only (`License` of its source). The tarball of
each is an asset: it is the exact source of the binary. The binary also
links musl (MIT) and the runtime of GCC (`libgcc.a`, `libgcc_eh.a`,
`crtbeginS.o`, `crtendS.o`): the GCC Runtime Library Exception 3.1
allows their static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD).
