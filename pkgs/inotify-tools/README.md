# inotify-tools

inotify-tools 4.25.9.0, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `inotifywait`, `inotifywatch` and the links `fsnotifywait` and
`fsnotifywatch` (the same programs with fanotify). Each program holds
the library libinotifytools. 4.25.9.0 is the last release in C; the
releases 4.26.x are a new port to Rust with a release each day.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.25.9.0`, or
`4.25.9.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `inotify-tools-RELEASE-linux-ARCH.tar.gz` | `./bin/inotifywait`, `./bin/inotifywatch`, `./bin/fsnotifywait`, `./bin/fsnotifywatch` |
| `inotify-tools-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `inotify-tools-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: inotify and fanotify (`fsnotifywait`, `fsnotifywatch`, or `--fanotify`:
the events of a whole file system or mount, as root), recursive watches,
the formats and the CSV output, `--include` and `--exclude` with
regular expressions.
Off: the API documentation (doxygen). The patch of this recipe
(`patches/inotify-tools-4.25.9.0-version.patch`) gives `configure.ac`
the version of the tag: upstream left 4.23.9.0 in it.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `4.25.9.0` of github.com/inotify-tools/inotify-tools and checks that it is the commit of `pkg.toml`. The source asset is the git archive of that commit; upstream publishes no tarball and no signature of 4.25.9.0. It applies the patch, runs `autogen.sh`, `configure` and `make` with `-all-static`, strips each program, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--help` (the version) of each program, `inotifywait` on a new file, `inotifywatch` on a change, `inotifywait --help` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

inotify-tools is GPL-2.0-or-later. The git archive and the patch are source assets. The programs are C++: libstdc++ of GCC is in the link (`[[exception]]` of `pkg.toml`). The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
