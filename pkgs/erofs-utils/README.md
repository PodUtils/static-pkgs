# erofs-utils

erofs-utils 1.9.4 (`mkfs.erofs`, `fsck.erofs`, `dump.erofs`), fully
static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6,
riscv64, ppc64le, s390x, loongarch64). It links lz4 1.11.1,
zstd 1.6.0, liblzma of xz 5.8.4 and zlib 1.4, each built from its
tarball of upstream: `mkfs.erofs -z` takes lz4, lz4hc, zstd, lzma and
deflate. It has no selinux, no libuuid, no FUSE and no other library.

podvm uses `mkfs.erofs --tar=f` for its rootless disk image (COORD-163
of podcrates). `mkfs.erofs` reads the tar stream from the file that
follows the image; for stdin, give `/dev/stdin`:

```sh
tar -C ROOT -c . | mkfs.erofs --tar=f IMAGE /dev/stdin
```

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.9.4`, or
`1.9.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `erofs-utils-RELEASE-linux-ARCH.tar.gz` | `./bin/mkfs.erofs`, `./bin/fsck.erofs`, `./bin/dump.erofs` |
| `erofs-utils-RELEASE-linux-ARCH.linked.txt` | each input file of the three static links, its owner, its licence and its source asset |
| `erofs-utils-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `erofs-utils-1.9.4.tar.xz` | the git archive of the commit of the tag `v1.9.4` |
| `lz4-1.11.1.tar.gz` | the release tarball of lz4 |
| `zstd-1.6.0.tar.gz`, `zstd-1.6.0.tar.gz.sig` | the release tarball of zstd and its signature |
| `xz-5.8.4.tar.xz`, `xz-5.8.4.tar.xz.sig` | the release tarball of xz and its signature |
| `zlib-1.4.tar.xz`, `zlib-1.4.tar.xz.asc` | the release tarball of zlib and its signature |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `make`, `musl-dev`,
   `linux-headers`, `pkgconf`, `autoconf`, `automake` and `libtool`. The
   Alpine packages are not pinned: `components.txt` records them.
2. It fetches the tag `v1.9.4` from git.kernel.org. It checks the
   signature of the tag object with `gpgv` and the key
   `43403A6C3512F58FBCDCD3C5517667E5996EE6AA` (Gao Xiang, the maintainer;
   `keys/`, from pgpkeys.git of kernel.org). It checks that the tag is
   the commit `f36cadb5c563995ab3aa8572a60ed6b721b9557d`. Upstream
   publishes no release tarball: the source asset is the git archive of
   the commit (`xz -T1`, the same bytes on each host).
3. It downloads the tarballs of lz4 and zstd and checks the SHA-256 of
   `pkg.toml`. lz4 signs no tarball; the SHA-256 is the one of the
   `.sha256` file of the release. It checks the signature of zstd with
   the key `4EF4AC63455FC9F4545D9B7DEF8FE99528B52FFD` (Zstandard Release
   Signing Key; from keyserver.ubuntu.com). It checks the signature of
   xz with the key `3690C240CE51B4670D30AD1C38EE757D69184620` (Lasse
   Collin) and of zlib with `5ED46A6721D365587791E2AA783FCD8E58BCAFBA`
   (Mark Adler), the keys of `pkgs/kmod` and `pkgs/git`.
4. It builds and installs `lib/` of lz4 and of zstd: the static
   library, the headers and the file of pkg-config. It builds liblzma of
   xz (no programs) and the static libz (on s390x with
   `-DHWCAP_S390_VX=HWCAP_S390_VXRS`, as `pkgs/git`).
5. It runs `autoreconf -fi` and `./configure` of erofs-utils with lz4,
   zstd, lzma and zlib, `--without-selinux --without-uuid --disable-fuse`, and with each
   other library off. It checks `config.h`. libtool links each program
   with `-all-static`.
6. It strips the three programs, checks that each is static and that it
   reports `erofs-utils) 1.9.4`, and writes the archive.
7. It reads the map that GNU ld writes for the link of each program
   (`scripts/link-inputs.py`), and writes one `linked.txt`.

`pkg.toml` gives the signer of the tag in `source.signer` with no
`source.signature`: the signature is in the tag object, not in a file.

## Check

`check.sh` runs on the runner after the build:

1. The members of the archive, `check-static.sh` of podcrates on each
   program, and the version line `PROGRAM (erofs-utils) 1.9.4`.
2. The `--tar=f` test. `tartest.py tar` writes a PAX tar stream with:
   the owners 1234:5678; a file with the mode 04755 and the xattr
   `security.capability` (a valid VFS_CAP_REVISION_2 value); a hard link
   to it; a symbolic link; a file with `system.posix_acl_access` (a valid
   binary ACL with a named user) and `user.test`; and the entry of the
   directory `d/` (42:43, 0750, a time, `user.late`) after its files.
   `mkfs.erofs --tar=f IMAGE /dev/stdin` reads the stream as a user with
   no privileges: as root, the check runs it as the user 65534 with
   `setpriv`. The check makes three images: no compression, `-zlz4hc`
   and `-zzstd`.
3. `fsck.erofs` checks each image.
4. `dump.erofs --path` gives the type, the owner, the links, the mode
   bits and the NID of each path, and the time of `d/`. The hard link
   has the NID of its target.
5. `tartest.py inode` reads each inode from the image with no code of
   erofs-utils: the full mode (with the setuid bit), the owner, and each
   xattr with its value. The check compares them with the stream
   (`tartest.py expect`).
6. `fsck.erofs --extract --preserve-perms`, as the same user, writes the
   files: the setuid bit, the hard link (two links, one inode), the
   symbolic link, the mode and time of `d/`. The data of the images with
   lz4hc and zstd is compressed and has the same bytes.
7. `-V` of each program in a `scratch` container with no network
   (`docker import` of the archive; the step is skipped with a message
   when there is no `docker` command), and `scripts/pkg.py linked` on
   `linked.txt`.

## Licence

erofs-utils is GPL-2.0-or-later; the files of `lib/` and `include/` are
`GPL-2.0-or-later OR Apache-2.0` (`COPYING` and `LICENSES/` of the
source). The git archive of the commit is the source asset. lz4 `lib/`
is BSD-2-Clause, zstd is `BSD-3-Clause OR GPL-2.0-only`, liblzma is
0BSD and zlib is Zlib; the tarball of each is an asset. musl is MIT. The programs also link the runtime of
GCC (`libgcc.a`, `libgcc_eh.a`, `crtbeginS.o`, `crtendS.o`): the GCC
Runtime Library Exception 3.1 allows their static link with no condition
on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
