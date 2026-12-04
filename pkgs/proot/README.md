# proot

PRoot 5.5.0 and CARE 2.3.0, fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6). `proot` gives chroot, mount --bind and binfmt_misc
(qemu) to a user that is not root, with ptrace. `care` runs a command
under proot and records each file that it uses in an archive, to run it
again on another host. They link talloc 2.5.0 and (care) libarchive
3.8.11 with zlib, xz and lzo, each built from its pinned source.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`5.5.0`, or
`5.5.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `proot-RELEASE-linux-ARCH.tar.gz` | `./bin/proot`, `./bin/care` |
| `proot-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `proot-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `proot-5.5.0.tar.xz` (the git
archive of the commit of the tag; upstream publishes no source tarball),
`uthash-2.3.0.tar.xz` (the git archive of the submodule `lib/uthash`),
and the tarballs of talloc (with its signature), zlib, xz, lzo and
libarchive (with their signatures, but lzo).

## Features

On: each option of proot 5.5.0 (`-r`, `-b`, `-w`, `-0`, `-q` for qemu,
`-k` for the kernel release, the extensions kompat, fake_id0,
link2symlink and portmap), the loader of proot in the binary, the seccomp
acceleration of ptrace, the 32-bit loader on amd64 (for x86 programs).
care with the archive formats of libarchive with gzip, xz and lzo. Off:
the Python extension (`WITHOUT_PYTHON=1`: it needs a static libpython).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the light tag
`v5.5.0` of github.com/proot-me/proot at the commit of `pkg.toml`
(upstream signs no tag) and writes the git archive of the commit. The
git archive has no submodule: the build puts the git archive of uthash
`v2.3.0` (the commit of the submodule) at `lib/uthash`. It checks and
builds each `[[dep]]`:

* talloc: the SHA-256 and the signature by
  `9147A339719518EE9011BCB54793916113084025` (the Samba Library
  Distribution Key; it signs the uncompressed tar; the key comes from
  keys.openpgp.org, and keyserver.ubuntu.com has an expired copy). The
  waf of talloc makes a shared library only: the build runs its
  `configure` for `config.h`, compiles `talloc.c` and
  `lib/replace/replace.c` into `libtalloc.a`, and writes `talloc.pc`.
* zlib, xz and libarchive: the pins and keys of `pkgs/libarchive`; lzo:
  the pin of `pkgs/squashfs-tools-ng`. libarchive has no programs, ACLs
  or xattrs.

`sys/queue.h` comes from `bsd-compat-headers` of Alpine (headers only:
musl has no `sys/queue.h`). Then `make` in `src/` builds `proot` and
`care` with `-static` in `LDFLAGS`. The build strips each program,
checks that it is static and its version, and runs `proot -b`, `proot
-0` and `care`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of both programs; when proot can
trace on the host, `proot -b`, `proot -0`, `proot -r` with an empty root,
and `care` (its archive has `re-execute.sh`); `proot -V` in a `scratch`
container, and `scripts/pkg.py linked`.

## Licence

PRoot and CARE are GPL-2.0-or-later; uthash is BSD-1-Clause; talloc is
LGPL-3.0-or-later; libarchive is BSD-2-Clause; zlib is Zlib; liblzma is
0BSD; lzo is GPL-2.0-or-later. The source of each is an asset. The
binaries also link musl (MIT) and the runtime of GCC with libstdc++ (the
link of care names it): the GCC Runtime Library Exception 3.1 allows its
static link with no condition on the source (`[[exception]]` of
`pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
