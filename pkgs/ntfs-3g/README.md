# ntfs-3g

NTFS-3G 2026.11.30, fully static with musl, for a Linux host (amd64,
arm64, i686, armv7, armv6, riscv64, ppc64le, s390x, loongarch64): the
NTFS file system in user space `ntfs-3g` and `lowntfs-3g` with the
internal FUSE of upstream (no libfuse), and the tools of ntfsprogs.

## Why it is here

GitHub #42 (a member of the team): hosts with no root on the outer
system, no KVM, no loop device and no nbd device (Colab and similar)
must put files (an SSH key, a first-boot script) into a Windows disk
image before its first boot, and read logs out of a stopped one. Ubuntu
apt was the only source. `ntfscp` and `ntfscat` do this on an unmounted
volume in a file, with no FUSE and no root.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`2026.11.30`, or `2026.11.30.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `ntfs-3g-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program below, and the links `mount.ntfs-3g`, `mount.lowntfs-3g` and `mkfs.ntfs` (the install of upstream puts them in `/sbin`) |
| `ntfs-3g-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `ntfs-3g-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The programs:

* The FUSE drivers: `ntfs-3g`, `lowntfs-3g`, and `ntfs-3g.probe`.
* ntfsprogs: `mkntfs`, `ntfscp`, `ntfscat`, `ntfsls`, `ntfsinfo`,
  `ntfsfix`, `ntfsclone`, `ntfsresize`, `ntfslabel`, `ntfsundelete`,
  `ntfscluster`, `ntfscmp`.
* The extras of upstream (`--enable-extras`): `ntfswipe`,
  `ntfstruncate`, `ntfsrecover`, `ntfsusermap`, `ntfssecaudit`.
* The quarantined programs of upstream (`--enable-quarantined`):
  `ntfsdump_logfile`, `ntfsmftalloc`, `ntfsmove`, `ntfsck`,
  `ntfsfallocate`. Upstream does not install them by default: they are
  not complete. Use them only on a copy of a volume.

The source, one copy for all hosts: `ntfs-3g_ntfsprogs-2026.11.30.tgz`
of upstream and the patches `version.patch` and `userns-setgroups.patch`.

No file has a setuid bit. A link gets no bare asset.

## Use

| Program | Needs at run time |
| --- | --- |
| ntfsprogs (`mkntfs`, `ntfscp`, `ntfscat`, `ntfsls`, `ntfsinfo`, `ntfsfix`, the others) | no FUSE and no root: read and write access to the image file or the device |
| `ntfs-3g`, `lowntfs-3g` as root | `/dev/fuse` |
| `ntfs-3g`, `lowntfs-3g` as a user | `/dev/fuse` that the user can open, and a user namespace with a mount namespace (`unshare -r -m`): see below |

Put a file into an unmounted volume and read it back:

```sh
ntfscp DISK-OR-PARTITION-FILE local.txt Windows/Setup/Scripts/SetupComplete.cmd
ntfscat DISK-OR-PARTITION-FILE Windows/Setup/Scripts/SetupComplete.cmd
```

The internal FUSE of NTFS-3G does not run `fusermount`. It opens
`/dev/fuse` and runs mount(2) itself, so a `fusermount` of the host does
not help. Measured on amd64 (2026-12-10), as the user `nobody` with a
volume in a file:

* `/dev/fuse` mode 0600: `failed to open /dev/fuse: Permission denied`.
* `/dev/fuse` mode 0666, no user namespace: `mount failed: Operation
  not permitted` (mount(2) needs root; upstream asks for a setuid
  `ntfs-3g`, and this package has no setuid bit).
* `/dev/fuse` mode 0666, `unshare -r -m ntfs-3g IMG DIR`: the mount, a
  write and `umount DIR` pass (with `userns-setgroups.patch`). The
  kernel must allow a user namespace and FUSE in it (Linux 4.18 and
  later). The mount is visible in that namespace only.

`mount -t ntfs-3g` runs `mount.ntfs-3g` (put it in `/sbin` or
`/usr/sbin`).

## Features

On: the internal FUSE (`--with-fuse=internal`), POSIX ACLs
(`--enable-posix-acls`), the mappings of the system extended attributes
(`--enable-xattr-mappings`), ntfsprogs with the extras and the
quarantined programs.

Off:

* `ntfsdecrypt` (`--enable-crypto`): it needs GnuTLS and libgcrypt,
  with nettle, GMP and libgpg-error: five more pinned libraries with
  their source assets for one program that decrypts EFS files with a
  key of a `.pfx` file. That cost is too high for this package now.
* The plugins of reparse points (`--disable-plugins`): they need
  dlopen, which a static program does not have.
* libuuid and libhd (`--without-uuid`, `--without-hd`): mkntfs makes a
  random GUID and reads the geometry of the device itself.
* `/etc/mtab` (`--disable-mtab`).

## Patches

Each patch is a source asset. Check each again on each upgrade of
NTFS-3G.

* `patches/version.patch`: `ntfs-3g.probe`, `ntfsck`,
  `ntfsdump_logfile` and `ntfsusermap` of upstream have no option that
  reports the version. The patch adds `-V` and `--version` (the form
  `PROGRAM vVERSION (libntfs-3g)` of the other programs). Reproducer:
  `ntfsck --version` gives `Failed to access '--version'` with no patch.
* `patches/userns-setgroups.patch`: after mount(2), the internal FUSE
  (`libfuse-lite/fusermount.c`) runs `setgroups(0, NULL)` when the
  effective user is root, and stops on a failure. In a user namespace
  with setgroups "deny" (`unshare -r`), setgroups gives EPERM: the
  mount passes but upstream unmounts it again. The patch ignores EPERM
  there (the groups cannot change, so nothing is to drop). Reproducer:
  as a user, `unshare -r -m ntfs-3g IMG DIR` gives `priv drop: setgroups
  failed: Operation not permitted` with no patch.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`. It
checks the SHA-256 of the tarball of upstream (the SHA-256 of the notes
of the GitHub release; upstream signs no tarball and no tag), checks
that the light tag `2026.11.30` of github.com/tuxera/ntfs-3g is the
commit of `pkg.toml` and that each file of the commit is in the tarball
with the same bytes. It applies the patches, runs `configure` and `make`
with `-all-static`, strips each program and checks that it is static.
It checks the version of each program, and `mkntfs`, `ntfscp`,
`ntfscat` and `ntfslabel` on a file. It writes `linked.txt` from the
maps of GNU ld.

The tarball comes from the distfiles mirror of Gentoo
(`distfiles.gentoo.org/distfiles/34/`), a copy of the tarball of
tuxera.com with the same bytes and the same SHA-256. tuxera.com refuses
the runners of GitHub (HTTP 403), and the GitHub release of upstream has
no asset. The lookaside of Fedora and the `.orig.tar.gz` of Debian have
the same bytes too.

`check.sh` runs after the build: the members of the archive, no setuid
bit, `check-static.sh` of podcrates, the version of each program;
`mkntfs` on a file of 64 MiB, `ntfscp` of a file of 300000 bytes and
`ntfscat` back with the same bytes; `ntfsls`, `ntfsinfo`, `ntfslabel`,
`ntfsfix -n`, `ntfs-3g.probe`, `ntfsresize --info`, `ntfscluster`,
`ntfsclone` and `ntfscmp`. With `/dev/fuse` and root (or `sudo -n`), it
mounts the file with `ntfs-3g`, writes a file, unmounts, reads the file
with `ntfscat` and runs `ntfsfix -n`; else it tells the reason and skips
the mount. Then `ntfs-3g --version` in a `scratch` container and
`scripts/pkg.py linked`.

## Licence

NTFS-3G is GPL-2.0-or-later. Its internal FUSE (`libfuse-lite`, from
FUSE 2.7) is under the GNU LGPLv2 (`COPYING.LIB`, the GNU Library
General Public License version 2). The tarball of upstream is the source
asset of both. The binaries also link musl (MIT) and the runtime of GCC:
the GCC Runtime Library Exception 3.1 allows its static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh`,
`scripts/pkglib2.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
