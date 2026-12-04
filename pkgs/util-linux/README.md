# util-linux

util-linux 2.42.4, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): each program of util-linux that needs no PAM, systemd or
SELinux, one static binary for each (80 or more: `mount`, `umount`,
`lsblk`, `findmnt`, `blkid`, `fdisk`, `sfdisk`, `cfdisk`, `losetup`,
`nsenter`, `unshare`, `setpriv`, `wipefs`, `script`, `hexdump`, `lscpu`,
`more`, `setterm`, `mkfs.cramfs`, `uuidgen`, `kill`, ...). It links
ncurses 6.6 (the common terminals built in), zlib 1.4 and libcap-ng 1.0,
each built from its pinned source of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.42.4`, or
`2.42.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `util-linux-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program |
| `util-linux-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `util-linux-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `util-linux-2.42.4.tar.xz` and its
signature `.tar.sign`, the tarballs of zlib and ncurses with their
signatures, and the git archive of libcap-ng 1.0.

The bare assets `PROGRAM-ARCH-Linux-full`: this release has those of the
programs `a` to `l` (`bare` of `pkg.toml`). A release of GitHub holds at
most 1000 assets, and 117 programs for nine hosts are 1053. The release
`util-linux-m-z` of the same version (`pkgs/util-linux-m-z`, the same
build) has the bare assets of the programs `m` to `z`.

## Use

`mount` and `umount` need the setuid bit for a mount by a user (`chmod
u+s` as root); the archive has no setuid file. `wall` and `write` need
the group `tty`.

## Features

On: libblkid, libmount, libfdisk, libsmartcols and libuuid in each
program, ncurses (`cfdisk`, `more`, `setterm`, `ul`), zlib (cramfs),
libcap-ng (`setpriv`), namespaces (`nsenter`, `unshare`). Off: `login`,
`su`, `runuser`, `chfn` and `chsh` (they need PAM), `lastlog2` (sqlite),
the systemd and udev support, SELinux, audit, libmagic (`more`),
readline (`fdisk` uses its own line input), cryptsetup (`mount` of
verity), the translations (NLS), the Python binding.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
the signature of the uncompressed tar by
`B0C64D14301CC6EFAEDF60E4E4B71D5EEC39C284` (Karel Zak), the tag
`v2.42.4` at the commit of `pkg.toml`, and that each file of the commit
has the same bytes in the tarball, but `ChangeLog` and `po/` (the release writes them again). It builds zlib, ncurses and libcap-ng
(`autoreconf` of its git archive), runs `configure --disable-shared` with
the options above, and `make` with `-all-static`. It keeps each ELF
program of the install, strips it, checks that it is static, a list of
programs, the version of `lsblk`, `setpriv` and `uuidgen`. It writes
`linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: `check-static.sh` of podcrates on each
program, 80 or more programs, `--version` of 19 programs, `uuidgen`,
`hexdump`, `lscpu`, `findmnt`, a GPT of `sfdisk` on a file, `wipefs`,
`lsblk --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

util-linux is GPL-2.0-or-later; parts are GPL-2.0-only,
GPL-3.0-or-later, LGPL-2.1-or-later, BSD-3-Clause or public domain
(`Documentation/licenses/`). ncurses is an MIT-style licence, zlib is
Zlib, libcap-ng is LGPL-2.1-or-later. Their source is an asset. The
binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
