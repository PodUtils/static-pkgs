# sudo

sudo 1.9.17p2 (the version 1.9.17.2 of `pkg.toml`), fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64):
`sudo` (and the link `sudoedit`), `visudo`, `sudoreplay`, `cvtsudoers`,
`sudo_logsrvd` and `sudo_sendlog`. The sudoers policy and the group
plugin are in `sudo`. They link OpenSSL 4.1.1 and zlib 1.4, each built
from its pinned tarball of upstream. Install `sudo` as `root:root` with
the set-user-ID bit (`chmod 4755`): the archive holds no set-user-ID
bit.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.9.17.2`, or
`1.9.17.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `sudo-RELEASE-linux-ARCH.tar.gz` | `./bin/sudo`, `./bin/visudo`, `./bin/sudoreplay`, `./bin/cvtsudoers`, `./bin/sudo_logsrvd`, `./bin/sudo_sendlog`, `./bin/sudoedit` |
| `sudo-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `sudo-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (zlib, openssl).

## Features

On: the sudoers policy (`/etc/sudoers`, `/etc/sudoers.d`), shadow
passwords (`crypt` of musl: SHA-512, SHA-256, MD5 and DES hashes; no
yescrypt), I/O logs (compressed with zlib) and `sudoreplay`, the log
server `sudo_logsrvd` and the log client of sudoers with TLS (OpenSSL),
`cvtsudoers` (JSON, CSV, LDIF), `sudoedit`, `visudo`, the time stamps,
the insults (`Defaults insults`), the secure path. The patch
`patches/sudo-1.9.17p2-openssl4-asn1.patch` builds the TLS code with
OpenSSL 4.
Off: PAM, intercept and noexec (each is a shared object: a static
program cannot load one; `Defaults intercept` and `noexec` do not
work), the Python plugin, LDAP and SSSD, SELinux, Kerberos, NLS. The
hashes of yescrypt of a host with libxcrypt do not verify with the
`crypt` of musl: use SHA-512 hashes for the users of sudo, or `NOPASSWD`
rules.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `59D1E9CCBA2B376704FDD35BA9F4C021CEA470FB` (Todd C. Miller, the maintainer; the key comes from keyserver.ubuntu.com), the tag `v1.9.17p2` of github.com/sudo-project/sudo at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball. It applies the patch, builds zlib and OpenSSL, runs `configure --disable-shared --enable-static-sudoers` and `make` with `-all-static`, strips each program, checks that it is static, the version and `visudo -c`. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `-V` of each program, `visudo -c` on a good and a bad file, `cvtsudoers -f json`, `cvtsudoers -V` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

sudo is ISC (some files are BSD or Zlib); OpenSSL is Apache-2.0; zlib is Zlib. Their tarballs and the patch are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
