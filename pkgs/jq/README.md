# jq

jq 1.8.2, the command-line JSON processor, fully static with musl, for a
Linux host (amd64, arm64). It uses the built-in Oniguruma for regular
expressions.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.8.2`, or
`1.8.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `jq-RELEASE-linux-ARCH.tar.gz` | `./bin/jq` |
| `jq-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `jq-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `jq-1.8.2.tar.gz` | the release tarball of upstream, with the source of Oniguruma in `vendor/oniguruma` |
| `jq-1.8.2.tar.gz.asc` | its signature by the release key of jq |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `make` and `musl-dev`. The
   Alpine packages are not pinned: `components.txt` records them.
2. It downloads the tarball and its signature. It checks the SHA-256 of
   `pkg.toml` and the signature by
   `93079A9511EFC0B7D6CDBFB5B0DA60FB454BAF18` (`keys/`). The key is
   `sig/jq-release-new.key` of <https://github.com/jqlang/jq>. jq keeps
   the signature of each release in `sig/` of its repository: the URL of
   the signature names a commit of `master`.
3. It fetches the tag `jq-1.8.2`, checks that it is the commit
   `34f7186b86743a083a589741b6cea95293524108`, and checks that each file
   of the commit has the same bytes in the tarball. The tarball adds the
   files of autotools. `docs/content/manual/manual.yml` is a symbolic
   link in the commit and a copy of its target in the tarball: the build
   checks that the bytes are the same.
4. It fetches the commit of the gitlink `vendor/oniguruma` from the URL of
   `.gitmodules`, and checks that each file of it has the same bytes in
   `vendor/oniguruma` of the tarball.
5. It runs `./configure --enable-all-static --with-oniguruma=builtin` and
   `make`.
6. It strips `jq`, checks that it is static, that it reports `jq-1.8.2`
   and that a regular expression works, and writes the archive.
7. It reads the map that GNU ld writes for the link of `jq`
   (`scripts/link-inputs.py`), and writes `linked.txt`.

`check.sh` runs on the runner after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, a filter with `map`, `add`
and `scan`, a large number, `--version` in a `scratch` container with no
network (`docker import` of the archive; the step is skipped with a
message when there is no `docker` command), and `scripts/pkg.py linked` on
`linked.txt`.

## Licence

jq is MIT. The tarball also holds Oniguruma (BSD-2-Clause), decNumber
(ICU) and `dtoa.c` of David M. Gay (a permissive notice): `COPYING` of the
source gives each notice. None asks for the source of a static link. The
tarball is an asset all the same. The binary also links musl (MIT) and
the runtime of GCC (`libgcc.a`, `libgcc_eh.a`, `crtbeginS.o`,
`crtendS.o`): the GCC Runtime Library Exception 3.1 allows their static
link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
