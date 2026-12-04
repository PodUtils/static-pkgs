# xdotool

xdotool 4.20260303.1, fake input of the keyboard and the mouse and the
control of the windows of X11 from the command line, fully static with
musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links a static X11 stack:
libX11, libxcb, libXext, libXi, libXtst and libxkbcommon of Alpine, and
libXau, libXdmcp, libXfixes and libXinerama built from their pinned
tarballs.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`4.20260303.1`, or `4.20260303.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `xdotool-RELEASE-linux-ARCH.tar.gz` | `./bin/xdotool` |
| `xdotool-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `xdotool-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `xdotool-4.20260303.1.tar.xz` (the
git archive of the commit of the tag; the release of upstream has no
source tarball) and the tarball and the signature of each `[[dep]]`
(libXau, libXdmcp, libXfixes, libXinerama).

## Features

On: each command of xdotool (`key`, `type`, `mousemove`, `click`,
`search`, `windowactivate`, `getdisplaygeometry`, `behave`, ...), XTEST
for the input, Xinerama for the screens, xkbcommon for the key names.
Off: `libxdo.so` (the target `xdotool.static` of upstream links libxdo
into xdotool), the manual page.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `pkgs/xclip/xlib.sh` (the
X11 stack and its keys: see `pkgs/xclip/README.md`). It checks the light
tag `v4.20260303.1` of github.com/jordansissel/xdotool at the commit of
`pkg.toml` (upstream signs no tag) and writes the git archive of the
commit. It builds the `[[dep]]` libraries from their checked tarballs,
and runs `make xdotool.static` with the libraries of `pkg-config
--static` and `-static`. It strips xdotool, checks that it is static and
its version. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `xdotool version`, the error with no
display; when the host has Xvfb, `mousemove` and `getmouselocation` on a
virtual X server and `getdisplaygeometry`; `xdotool version` in a
`scratch` container, and `scripts/pkg.py linked`.

## Licence

xdotool is BSD-3-Clause. The libraries of X.Org are MIT or X11;
libxkbcommon is MIT. The source of each `[[dep]]` is an asset. The
binary also links musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
