# python3

CPython 3.15.2, the Python interpreter, fully static with musl, for a
Linux host (each of `hosts` in `pkg.toml`): `python3` with each extension module of the
standard library in the binary, and the standard library in the archive.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.15.2`, or
`3.15.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `python3-RELEASE-linux-ARCH.tar.gz` | `./bin/python3.15`, the symbolic links `./bin/python3` and `./bin/python` to it, `./lib/python3.15/` (the standard library, with checked-hash `.pyc` files) |
| `python3-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `python3-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The bare asset `python3.15-UNAME_M-Linux-full` (and `python3`, `python`)
is the interpreter alone: it needs a `lib/python3.15` beside its
directory (`PREFIX/bin/python3`, `PREFIX/lib/python3.15/os.py`), so use
the archive.

The source, one copy for all hosts: `Python-3.15.2.tar.xz`, and the
source of each library of the link (OpenSSL, SQLite, zlib, bzip2, xz,
zstd, libffi, ncurses, readline, util-linux), with its signature when
upstream signs it.

## Features

Unpack the archive into one directory and run `./bin/python3`: python
finds its prefix from the path of its binary. The prefix of the build is
`/`: the image of the release (`/bin/python3`) uses it. Each extension
module is in the binary (`sys.builtin_module_names`); `lib-dynload` is
empty:

* `ssl`, `hashlib` (OpenSSL 4.1.1; the CA files of `/etc/ssl` of the
  host), `sqlite3` (SQLite 3.54.1 with FTS4, FTS5, R*Tree, math),
  `zlib`, `bz2`, `lzma`, `compression.zstd`, `ctypes` (libffi; a static
  program cannot load a shared library: `ctypes.CDLL` of a file fails),
  `readline` (GNU readline), `curses`, `curses.panel` (ncurses with the
  common terminals built in), `decimal` (the bundled libmpdec), `uuid`
  (libuuid), `xml.parsers.expat` (the bundled expat), and each module of
  the standard library that needs no other library.

Off: `tkinter`, IDLE and `turtledemo` (no Tk), `dbm.gnu` and `dbm.ndbm`
(`dbm.sqlite3` is on), the test suite (`test`), `ensurepip` installs no
pip at build time (the module is in the archive: `python3 -m ensurepip`),
`python3-config` and the static libpython. `python3 --version` reports
the version.

## Scripts

Two files of the library have a shebang:
`lib/python3.*/ctypes/macholib/fetch_macholib` (`#!/bin/sh`, for macOS)
and `lib/python3.*/encodings/rot_13.py` (`#!/usr/bin/env python`).
`python3` imports the module and does not run the shebang; it does not
use `fetch_macholib`. The archive has the interpreter, so no file of the
host is necessary. `scripts.txt` of this directory lists them (T-022).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. The source is that of the
recipe of soarpkgs 55c774a (`binaries/python3/static.nixpkgs.stable.yaml`,
`pkgsStatic.python3` of nixpkgs): the release tarball of python.org.

1. It downloads the tarball and checks its SHA-256 (upstream signs it
   with Sigstore only, PEP 761). It checks that the tag `v3.15.2` is the
   pinned commit, and that each file of the commit is in the tarball
   with the same bytes.
2. It builds each library from its pinned source, static only, and
   checks the signature of each signed tarball with the key of its
   signer in `keys/`.
3. It runs `configure` with `MODULE_BUILDTYPE=static` (each module of
   `Modules/Setup.stdlib` in the interpreter), `--disable-shared` and
   `-static`, and `make`. GNU ld writes the map of the link of `python`.
   It checks that `Modules/config.c` has each module of a library.
4. It installs, removes the tests, Tk parts and `config-3.15`, compiles
   the standard library to checked-hash `.pyc` files, checks that the
   binary is static, its version, its prefix and the imports. It writes
   `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members out of `lib/`,
`lib/python3.15/os.py`, `check-static.sh` of podcrates, the version, the
imports, the prefix in the archive, a test script (compression round
trips, hashes, an SSL context, an FTS5 table of sqlite3, a ctypes
callback, decimal, uuid, expat, json, a subprocess, threads), the
version and the imports in a `scratch` container, and `scripts/pkg.py
linked`.

## Licence

CPython is PSF-2.0 (`Python-2.0`, `LICENSE`); its bundled libmpdec is
BSD-2-Clause, expat and HACL* are MIT. OpenSSL is Apache-2.0, SQLite is
in the public domain, zlib is Zlib, bzip2 is bzip2-1.0.6, xz is 0BSD,
zstd is BSD-3-Clause, libffi is MIT, ncurses is
X11-distribute-modifications-variant, libuuid is BSD-3-Clause, GNU
readline is GPL-3.0-or-later. The source of each part is an asset. The
binary also links musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
