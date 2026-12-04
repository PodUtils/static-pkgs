# dbus

D-Bus 1.16.4, the message bus daemon and its tools, fully static with
musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `dbus-daemon`, `dbus-send`,
`dbus-monitor`, `dbus-launch`, `dbus-run-session`, `dbus-uuidgen`,
`dbus-cleanup-sockets`, `dbus-test-tool` and
`dbus-update-activation-environment`. It links expat 2.11.0, built from
its pinned tarball.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.16.4`, or
`1.16.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `dbus-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program above, `./share/dbus-1/session.conf`, `./share/dbus-1/system.conf` |
| `dbus-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `dbus-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `dbus-1.16.4.tar.xz` of upstream and
its signature, the patch `version-option.patch`, and
`expat-2.11.0.tar.xz` and its signature.

## Use

The programs use the paths of a distribution: `/usr/share/dbus-1` (the
configuration of the buses, the services), `/etc/dbus-1`, `/var/lib/dbus`
(the machine ID) and `/run/dbus` (the socket of the system bus). Copy
`share/dbus-1/*.conf` to `/usr/share/dbus-1/`, or give the file with
`--config-file`:

```sh
dbus-run-session --config-file=share/dbus-1/session.conf --dbus-daemon=bin/dbus-daemon -- PROGRAM
```

## Features

On: the session bus and the system bus, epoll, inotify (the daemon reads
a changed configuration again), the activation of services
(`traditional_activation`), the statistics interface, the user session,
each tool. `dbus-launch` has no X11: it starts a session bus for a shell
(`dbus-launch --sh-syntax`), but it does not autolaunch a bus for an X
display. Off: systemd, X11, SELinux, AppArmor, libaudit (no such library
on the hosts of PodUtils), the documents and the tests. Not in the
archive: `dbus-daemon-launch-helper` (the setuid helper of the
activation of a system service); the system bus starts a service with
it from `/usr/libexec`.

## Patch

`patches/version-option.patch`: `dbus-send`, `dbus-monitor`,
`dbus-test-tool` and `dbus-update-activation-environment` take
`--version` and print `NAME VERSION`. Upstream, these programs have no
option for their version, and each binary of a release reports its
version (`AGENTS.md`). Reproducer: `dbus-send --version` of upstream
prints its usage and exits 1. Check it again on each upgrade of D-Bus.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the
tarball and its signature by `DA98F25C0871C49A59EAFF2C4DE8FF2A63C7CC90`
(Simon McVittie, a maintainer of D-Bus; a subkey signs; the key comes
from keys.openpgp.org), the tag `dbus-1.16.4` of
gitlab.freedesktop.org/dbus/dbus at the commit of `pkg.toml`, and that
each file of the commit has the same bytes in the tarball. It applies the
patch, builds expat from its checked tarball (the pin and key of
`pkgs/libarchive`), and runs meson with `--default-library=static` and
`-static` for each link. It strips each program, checks that it is
static and its version, and that `dbus-send` lists the names of a
session bus of `dbus-run-session`. It writes `linked.txt` from the maps
of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `--version` of each program,
`dbus-uuidgen`; a session bus of `dbus-run-session` with `session.conf`
of the archive, in which `dbus-send` lists the names and calls `GetId`,
and `dbus-monitor` sees a signal of `dbus-send`; `dbus-daemon --version`
in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

D-Bus is AFL-2.1 OR GPL-2.0-or-later; some files are MIT or BSD. expat
is MIT. The source of each is an asset. The binaries also link musl
(MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source (`[[exception]]`
of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
