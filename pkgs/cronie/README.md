# cronie

cronie 1.7.2, the cron daemon and its tools, fully static with musl, for
a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `crond`, `crontab`, `cronnext` and
`anacron`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.7.2`, or
`1.7.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `cronie-RELEASE-linux-ARCH.tar.gz` | `./bin/crond`, `./bin/crontab`, `./bin/cronnext`, `./bin/anacron` |
| `cronie-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `cronie-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `cronie-1.7.2.tar.gz` of upstream.

## Install

`crontab` changes the crontab of a user that is not root only when it is
setuid root (or setgid to the group of `/var/spool/cron`). The archive
holds it as a normal file with mode 0755. Install it as root:

```sh
install -o root -g root -m 4755 bin/crontab /usr/bin/crontab
install -o root -g root -m 0755 bin/crond /usr/sbin/crond
```

The programs use the paths of a distribution: `/etc/crontab`,
`/etc/cron.d`, `/etc/cron.allow`, `/etc/cron.deny`, `/var/spool/cron`,
`/etc/anacrontab`, `/var/spool/anacron`, `/run/crond.pid`. `crontab -e`
runs `VISUAL`, `EDITOR` or `/usr/bin/vi`.

## Features

On: inotify (crond reads a changed crontab at once), the system crontab
`/etc/crontab` and `/etc/cron.d`, anacron, `cronnext`, `crontab -T` (a
test of the syntax). Off: PAM, SELinux and libaudit (no such library on
the hosts of PodUtils). crond sends the output of a job with
`/usr/sbin/sendmail` when it exists (`MAILTO`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. cronie signs no tarball and
no tag: the build checks the SHA-256 of the tarball (the asset of the
GitHub release), the light tag `cronie-1.7.2` of
github.com/cronie-crond/cronie at the commit of `pkg.toml`, and that each
file of the commit has the same bytes in the tarball. It runs
`configure` with `--with-inotify --enable-anacron --enable-syscrontab
--without-pam --without-selinux --without-audit`, `-std=gnu17` (cronie
1.7.2 does not compile as C23, the default of GCC 15) and `-static`, and
`make`. It strips each program, checks that it is static and its
version, and runs `crontab -T` and `cronnext`. It writes `linked.txt`
from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of each program, `crontab -T` on a
good and a bad crontab, the next time of a job of `cronnext`, a job of
`anacron` in a spool directory of the check, `crond -V` in a `scratch`
container, and `scripts/pkg.py linked`.

## Licence

cron of cronie is ISC; anacron is GPL-2.0-or-later; `obstack/` (anacron
on musl) is LGPL-2.1-or-later. The tarball is a source asset. The
binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
