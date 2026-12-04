# xorriso

GNU xorriso 1.5.8.pl02, the tool that makes, reads and changes ISO 9660
images (Rock Ridge, Joliet, El Torito, zisofs, jigdo) and writes optical
media, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64):
`xorriso`, and its personalities `xorrisofs` (mkisofs), `osirrox` and
`xorrecord` (cdrecord).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.5.8`, or
`1.5.8.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `xorriso-RELEASE-linux-ARCH.tar.gz` | `./bin/xorriso`, and the symbolic links `./bin/xorrisofs`, `./bin/osirrox`, `./bin/xorrecord` to it |
| `xorriso-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `xorriso-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `xorriso-1.5.8.pl02.tar.gz`, the
release tarball of GNU, and its signature `xorriso-1.5.8.pl02.tar.gz.sig`;
`zlib-1.4.tar.xz`, `bzip2-1.0.8.tar.gz`, `ncurses-6.6.tar.gz`,
`readline-8.3.tar.gz`, `attr-2.6.0.tar.xz`, `acl-2.4.0.tar.xz`, each with
its signature.

## Features

On: libburn, libisofs, libisoburn and libjte of the tarball in one
program; zisofs compression (zlib), jigdo templates (bzip2 of libjte,
with threads), ACLs (libacl) and extended attributes, the Linux file
attributes (chattr) and project ids, GNU readline in the dialog mode
(`xorriso -dialog on`), the external filters (`-external_filter`). The
version of the package is 1.5.8: the tarball is its second patch level,
and `xorriso -version` reports `1.5.8.pl02`.

Off: libcdio, the translations, the manual pages and the info manual,
`xorriso-tcltk` (a Tcl/Tk script) and `xorriso-dd-target`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`.
soarpkgs 55c774a has no recipe of xorriso: the source is the official
upstream (www.gnu.org/software/xorriso).

1. It downloads the release tarball of ftp.gnu.org and checks its
   SHA-256 and its signature by the key of Thomas Schmitt, the
   maintainer (`keys/`, from `gnu-keyring.gpg` of ftp.gnu.org). The GNU
   tarball has no git tag: `pkg_source_tarball` of `scripts/pkglib2.sh`
   gets this source with no tag (the owner, 2026-12-03).
2. It builds zlib, bzip2, ncurses, readline, attr and acl from their
   pinned sources, static only.
3. It runs `configure` and `make` with `-all-static`, and checks that
   configure enables readline, zlib, libjte, bzip2, ACL and xattr. GNU ld
   writes the map of the link.
4. It strips the binary, checks that it is static and its version, makes
   an image and finds a file in it. It writes `linked.txt` from the map
   of GNU ld.

`check.sh` runs after the build: the members and the links,
`check-static.sh` of podcrates, `xorriso -version` (with readline), the
versions of `xorrisofs` and `xorrecord`, an image of `xorrisofs`
(Rock Ridge, Joliet, MD5) that `xorriso` checks and lists, the tree of
`osirrox -extract`, a change of the image (a removed file, a new zisofs
file), `xorriso -version` in a `scratch` container, and
`scripts/pkg.py linked`.

## Licence

GNU xorriso is GPL-3.0-or-later; libburn, libisofs, libisoburn and
libjte are GPL-2.0-or-later (`COPYING` and `COPYRIGHT` of the source).
GNU readline is GPL-3.0-or-later, ncurses is
X11-distribute-modifications-variant, zlib is Zlib, bzip2 is
bzip2-1.0.6, attr and acl are LGPL-2.1-or-later. The source of each part
is an asset. The binary also links musl (MIT) and the runtime of GCC: the
GCC Runtime Library Exception 3.1 allows its static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
