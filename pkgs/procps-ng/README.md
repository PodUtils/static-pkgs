# procps-ng

procps-ng 4.0.7, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `ps`, `top`, `free`, `kill`, `pgrep`, `pkill`, `pidof`,
`pidwait`, `pmap`, `pwdx`, `slabtop`, `sysctl`, `tload`, `uptime`,
`vmstat`, `w`, `watch` and `hugetop`. Each program holds the library
libproc2; `pkill` and `pidwait` are links to `pgrep`. It links ncurses 6.6 (with the entries of the common terminals
built in), built from its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.0.7`, or
`4.0.7.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `procps-ng-RELEASE-linux-ARCH.tar.gz` | `./bin/ps`, `./bin/top`, `./bin/free`, `./bin/kill`, `./bin/pgrep`, `./bin/pidof`, `./bin/pmap`, `./bin/pwdx`, `./bin/slabtop`, `./bin/sysctl`, `./bin/tload`, `./bin/uptime`, `./bin/vmstat`, `./bin/w`, `./bin/watch`, `./bin/hugetop`, `./bin/pkill`, `./bin/pidwait` |
| `procps-ng-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `procps-ng-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (ncurses).

## Features

On: ncurses for `top`, `watch`, `slabtop` and `hugetop` (a host with no
terminfo database works for the common terminals), `watch` with 8-bit
and UTF-8 output (`--enable-watch8bit`), `pidwait` (pidfd).
Off: systemd and elogind (the session data of `w`, `ps -o unit`: no
libsystemd for a static link), NLS (no message catalogs), `skill` and
`snice` (off by default upstream). `w` reads the utmp file of the host;
musl has no utmp, so `w` shows no users.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by the key `5D2FB320B825D93904D205193938F96BDF50FEA5` (Craig Small, the maintainer; the signing subkey is `5D3DF0F538B327C0AA7A77A2022166C0FF3C84E3`; the key comes from keys.openpgp.org), the tag `v4.0.7` of gitlab.com/procps-ng/procps at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It builds ncurses, runs `configure` and `make` with `-all-static`, strips each program, checks that it is static, and runs `ps`, `free` and `sysctl`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, `ps`, `pgrep`, `pidof`, `pmap`, `pwdx`, `kill`, `free`, `uptime`, `vmstat`, `sysctl`, `top -b` with no terminfo database, `ps --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

The programs of procps-ng are GPL-2.0-or-later; libproc2 is LGPL-2.1-or-later; ncurses is an MIT-style licence. Their tarballs are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
