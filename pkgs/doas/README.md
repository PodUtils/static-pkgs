# doas

OpenDoas 6.8.2 (the portable doas of OpenBSD), fully static with musl,
for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64, ppc64le, s390x,
loongarch64): `doas`. doas runs a command as another
user by the rules of `/etc/doas.conf`. Install it as `root:root` with the
set-user-ID bit (`chmod 4755`): the archive holds no set-user-ID bit.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`6.8.2`, or
`6.8.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `doas-RELEASE-linux-ARCH.tar.gz` | `./bin/doas` |
| `doas-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `doas-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature.

## Features

On: shadow passwords (`/etc/shadow`, `crypt` of musl: SHA-512, SHA-256,
MD5 and DES hashes; no yescrypt), the `persist` option (timestamps in
`/run/doas`), `-C` (check a configuration file), `-L`, `-s`,
`--version` (a patch of this recipe:
`patches/opendoas-6.8.2-version.patch`).
Off: PAM (a static program cannot load a PAM module). The hashes of
yescrypt of a host with libxcrypt do not verify with the `crypt` of
musl: use SHA-512 hashes for the users of doas, or `nopass` rules.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `C4B6FBA98211F7EFF35DEB73335C1D17EC3D6E35` (Duncan Overbruck, the maintainer; the key comes from keyserver.ubuntu.com; it expired on 2026-01-13, after the signature of 2022), the tag `v6.8.2` of github.com/Duncaen/OpenDoas at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It applies the patch, runs `configure --enable-static` and `make`, strips the program, checks that it is static, the version and `doas -C`. It writes `linked.txt` from the map of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `doas --version`, `doas -C` on a valid and a bad file, the decisions of two rules (as root), `doas --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

OpenDoas is ISC (some files are BSD-2-Clause or BSD-3-Clause). Its tarball and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
