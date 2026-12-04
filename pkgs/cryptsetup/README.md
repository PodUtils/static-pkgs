# cryptsetup

cryptsetup 2.8.9, the tools of the disk encryption of Linux (dm-crypt,
dm-verity, dm-integrity), fully static with musl, for a Linux host
(amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): `cryptsetup`, `veritysetup`, `integritysetup`.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.8.9`, or
`2.8.9.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `cryptsetup-RELEASE-linux-ARCH.tar.gz` | `./bin/cryptsetup`, `./bin/veritysetup`, `./bin/integritysetup` |
| `cryptsetup-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `cryptsetup-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `cryptsetup-2.8.9.tar.xz` and its
signature `cryptsetup-2.8.9.tar.sign`, `openssl-4.1.1.tar.gz` and `.asc`,
`util-linux-2.42.4.tar.xz` and `.tar.sign`, `LVM2.2.03.44.tgz` and
`.asc`, `json-c-0.19.tar.gz`, `popt-1.19.tar.gz`.

## Features

On: LUKS1 and LUKS2 (format, open, close, resize, add and remove keys,
tokens of the kernel keyring, header backup and restore, online and
offline reencryption), plain dm-crypt, loop-AES, TrueCrypt and
VeraCrypt, BitLocker, FileVault2 and FVAULT2, the OPAL self-encrypting
drives (`HW_OPAL`), the crypto backend OpenSSL 4.1.1 with PBKDF2 and
Argon2 (`--pbkdf argon2id`), the kernel crypto API for the benchmark
(`KERNEL_CAPI`), libblkid for the probe of signatures (`BLKID`), the
kernel keyring (`KEYRING`), timestamps after 2038. `veritysetup`
(dm-verity with FEC) and `integritysetup` (dm-integrity).

Off: the external tokens and the ssh token (they load a shared library),
udev synchronisation of libdevmapper, SELinux, the translations, the
manual pages.

At run time, `open`, `close` and `integritysetup format` need root and
the device mapper of the kernel (`/dev/mapper/control`). `luksFormat`,
`luksDump`, `luksAddKey`, `open --test-passphrase` and `veritysetup
format` and `verify` work on a file with no root. Each tool reports its
version with `--version`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. The source is that of the
recipe of soarpkgs 55c774a (`binaries/cryptsetup/static.nixpkgs.stable.yaml`,
the static cryptsetup of nixpkgs): gitlab.com/cryptsetup/cryptsetup and
its release tarballs on kernel.org.

1. It downloads the tarball of kernel.org and checks its SHA-256 and the
   signature of Milan Broz, the maintainer (`keys/`, of the uncompressed
   tar). It checks that the tag `v2.8.9` is the pinned commit, and that
   each file of the commit is in the tarball with the same bytes (but
   the translations of `po/`).
2. It builds each library from its pinned source, static only: OpenSSL
   (the pin of `pkgs/openssl`), libblkid and libuuid of util-linux (the
   pin of `pkgs/util-linux`), json-c (cmake), popt, and libdevmapper of
   LVM2 (`make device-mapper`, no udev). Each signed tarball is checked
   with the key of its signer in `keys/`.
3. It runs `configure` with `--with-crypto_backend=openssl` and `make`
   with `-all-static`. GNU ld writes the map of each link.
4. It strips the binaries, checks that they are static and their
   versions, and makes and opens a LUKS2 header in a file. It writes
   `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members, `check-static.sh` of
podcrates, the version of each tool, the OpenSSL backend with Argon2,
a LUKS2 header in a file (PBKDF2 and Argon2id keys, `isLuks`,
`open --test-passphrase`, `luksDump`, `luksUUID`), a hash tree of
`veritysetup` (`format`, `verify`, and a change that `verify` finds),
`integritysetup` (a superblock with the device mapper; else `dump`
refuses a file of zeros), `cryptsetup --version` in a `scratch`
container, and `scripts/pkg.py linked`.

## Licence

cryptsetup is GPL-2.0-or-later with an exception for the link with
OpenSSL; libcryptsetup is LGPL-2.1-or-later; the internal Argon2 is
CC0-1.0 OR Apache-2.0. libdevmapper is LGPL-2.1-only, libblkid
LGPL-2.1-or-later, libuuid BSD-3-Clause, json-c and popt MIT, OpenSSL
Apache-2.0. The source of each part is an asset. The binaries also link
musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1
allows its static link with no condition on the source
(`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
