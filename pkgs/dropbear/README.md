# dropbear

Dropbear SSH 2026.94, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64): the server `dropbear`, the client `dbclient`, `dropbearkey` and
`dropbearconvert`, each a program apart. It links zlib 1.4, built from
its pinned tarball of upstream.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2026.94`, or
`2026.94.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `dropbear-RELEASE-linux-ARCH.tar.gz` | `./bin/dropbear`, `dbclient`, `dropbearkey`, `dropbearconvert` |
| `dropbear-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `dropbear-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `dropbear-2026.94.tar.bz2` and its
signature `.asc`, `zlib-1.4.tar.xz` and its signature `.asc`.

## Use

`dropbear` reads its host keys from `/etc/dropbear` (`-r FILE` gives
another; `-R` makes keys when they are missing). `-D DIR` gives the
directory of `authorized_keys`. `dbclient -J` runs `/usr/bin/dbclient`
for a proxy jump.

## Features

On: the compression of zlib, the key types ed25519, ecdsa and rsa, the
security keys of FIDO (`sk-` types) on the server, X11 and agent
forwarding, `dropbearconvert` of OpenSSH keys. Off: PAM, and the `scp` of
Dropbear (the package `openssh` has `scp`).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`. It checks the SHA-256 of the tarball and
its signature by `F7347EF2EE2E07A267628CA944931494F29C6773` (the
Dropbear release key of Matt Johnston), the tag `DROPBEAR_2026.94` at
the commit of `pkg.toml`, and that each file of the commit has the same
bytes in the tarball. It builds zlib, runs `configure --enable-static`
and `make STATIC=1`, strips each program, checks that it is static, that
`dropbear -V` reports the version, that `dropbearkey` makes an ed25519
key, and, as root in the container, that `dbclient` logs in to `dropbear`
on a local port with that key (`dropbear` refuses an `authorized_keys`
under a directory that others can write, as `/tmp`). It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates, `-V` of `dropbear` and `dbclient`,
`dropbearkey` and `dropbearconvert`, `dropbear -V` in a `scratch` container, and
`scripts/pkg.py linked`.

## Post-quantum

Measured on `dropbear-2026.94.1` (linux-amd64) on 2026-12-08:

* The build does not change `default_options.h` (no `localoptions.h`).
  Upstream `DROPBEAR_MLKEM768` and `DROPBEAR_SNTRUP761` are `1` there,
  so both hybrid key exchanges are in the binaries:
  `mlkem768x25519-sha256` and `sntrup761x25519-sha512`.
* `ssh -v` of `openssh-10.6.2.1` negotiated `mlkem768x25519-sha256` with
  the static `dropbear` on a local port. It also negotiated
  `sntrup761x25519-sha512` when it offered only that algorithm.
* `dbclient -V` does not list the key exchange algorithms. A
  `dbclient` to `dropbear` login works; its key exchange is not shown.
* Dropbear has no post-quantum host key or signature.

## Licence

Dropbear is MIT; its bundled libtomcrypt and libtommath are public domain,
and `LICENSE` of the source gives the notice of each other file. zlib is
Zlib. The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition on
the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
