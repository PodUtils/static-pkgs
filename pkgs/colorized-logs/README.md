# colorized-logs

colorized-logs 2.7, the tools for logs with ANSI colours, fully static
with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `ansi2html`, `ansi2txt`,
`pipetty` (and `lesstty`, the same program with another name) and
`ttyrec2ansi`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.7`, or
`2.7.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `colorized-logs-RELEASE-linux-ARCH.tar.gz` | `./bin/ansi2html`, `./bin/ansi2txt`, `./bin/pipetty`, `./bin/ttyrec2ansi`, `./bin/lesstty` (a symbolic link to `pipetty`) |
| `colorized-logs-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `colorized-logs-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `colorized-logs-2.7.tar.xz` (the git
archive of the commit of the signed tag `v2.7`) and the patch
`colorized-logs-2.7-version.patch`.

## Features

On: each tool of colorized-logs. `ansi2txt` removes the ANSI codes.
`ansi2html` changes the ANSI colours to HTML. `pipetty` runs a command
on a pseudoterminal, so that the command writes colours into a pipe.
`lesstty` is `pipetty` that also runs `less -R`. `ttyrec2ansi` changes a
ttyrec record to its terminal output. `--version` as the one argument of
each tool (a patch of this recipe:
`patches/colorized-logs-2.7-version.patch`): the tool prints `NAME
(colorized-logs) 2.7` and exits 0.

Off: the manual pages are not in the archive.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`. It
follows the recipe of soarpkgs 55c774a
(`binaries/colorized-logs/static.official.source.yaml`): cmake and ninja.

1. It fetches the tag `v2.7` of github.com/kilobyte/colorized-logs. The
   build checks that the tag is the commit of `pkg.toml`, and the
   signature of the tag object by the key of Adam Borowski, the author
   (`keys/`). The source asset is the git archive of the commit.
   Upstream publishes no release tarball.
2. It applies the patch, and runs cmake with `-static`. GNU ld writes
   the map of each link.
3. It strips the tools, checks that they are static, the version of each
   tool, and `ansi2txt`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each tool, a small task
for each tool (`ansi2txt`, `ansi2html`, `pipetty`, `ttyrec2ansi`),
`ansi2txt --version` in a `scratch` container, and `scripts/pkg.py
linked`.

## Licence

colorized-logs is MIT (`LICENSE` of the source). The git archive and the
patch are source assets. The binaries also link musl (MIT) and the
runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static
link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
