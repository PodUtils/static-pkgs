# xclip

xclip 0.13, the X selections (the clipboard) from the command line, fully
static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links a static X11
stack: libX11, libxcb, libXext and libICE of Alpine, and libXau,
libXdmcp, libSM, libXt and libXmu built from their pinned tarballs.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`0.13`, or
`0.13.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `xclip-RELEASE-linux-ARCH.tar.gz` | `./bin/xclip`, and the scripts `./bin/xclip-copyfile`, `xclip-cutfile`, `xclip-pastefile` |
| `xclip-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `xclip-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `xclip-0.13.tar.xz` (the git archive
of the commit of the tag; upstream publishes no source tarball) and the
tarball and the signature of each `[[dep]]` (libXau, libXdmcp, libSM,
libXt, libXmu).

## Features

On: each option of xclip 0.13 (the selections primary, secondary and
clipboard, `-target`, `-loops`, `-sensitive`, `-rmlastnl`). xclip talks
to the X server of `DISPLAY` over a socket; it loads no module. Off: the
input methods and locale modules of libX11 (xclip uses none).

## Scripts

`xclip-copyfile`, `xclip-cutfile` and `xclip-pastefile` are POSIX sh
scripts of upstream (`#!/bin/sh`). They need `/bin/sh`, `tar` and
`xclip` on the `PATH` of the host: the static `busybox` or `dash` and
`tar` of this repository can supply them. `scripts.txt` of this
directory lists them (T-022). They are not bare assets: a bare asset is
a binary.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `xlib.sh` of this
directory. It checks the light tag `0.13` of github.com/astrand/xclip at
the commit of `pkg.toml` (upstream signs no tag) and writes the git
archive of the commit. `xlib.sh` installs the static X libraries of
Alpine (`*-static`, MIT or X11) and builds the others from their tarballs
of xorg.freedesktop.org, each checked by its SHA-256 and its signature:
`4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E` (Alan Coopersmith, his key of
2007; a subkey signs), `3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2` (Alan
Coopersmith, his key of 2024) and
`3BB639E56F861FA2E86505690FDD682D974CA72A` (Matt Turner; a subkey
signs). The keys come from keyserver.ubuntu.com. Then the build runs
`autoreconf`, `configure` with the libraries of `pkg-config --static`,
and `make` with `-static`. It strips xclip, checks that it is static and
its version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-version`, the error with no display;
when the host has Xvfb, a copy to the clipboard of a virtual X server
and a paste of it; `-version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

xclip is GPL-2.0-or-later. The libraries of X.Org are MIT or X11. The
source of each is an asset. The binary also links musl (MIT) and the
runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static
link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
