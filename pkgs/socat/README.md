# socat

socat 1.8.1.3, the relay of bytes between two addresses, fully static
with musl, for a Linux host (amd64, arm64, i686, armv7, armv6,
riscv64, ppc64le, s390x). The build links OpenSSL
4.1.1 (the addresses `OPENSSL:` and `OPENSSL-LISTEN:`), with the patch
`patches/socat-1.8.1.3-openssl4-asn1.patch` for its API. No readline:
GNU readline is GPL-3.0-or-later, and socat is GPL-2.0-only.
All the other addresses (TCP, UDP, UNIX, PIPE, EXEC, SYSTEM, PTY, TUN,
VSOCK and the others) are in the binary.

## Assets

For each host ARCH (`amd64`, `arm64`) and release RELEASE (`1.8.1.3`, or
`1.8.1.3.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `socat-RELEASE-linux-ARCH.tar.gz` | `./bin/socat` |
| `socat-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `socat-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `socat-1.8.1.3.tar.xz` | the git archive of the pinned commit |

## Source

The home page of socat (dest-unreach.org/socat) names the git repository
<https://repo.or.cz/socat.git>. Upstream serves its tarball by HTTP only,
with no signature, and its HTTPS has no valid certificate. Thus the build
uses the tag `tag-1.8.1.3` at the commit
`12c08bf66d709fba17035ce95d85bd218428d9ba`. The commit has `configure.ac`,
not `configure`: the build makes `configure` with `autoconf` of Alpine.
The source asset is the git archive of the commit (`xz` with one thread:
the same bytes on each host).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `make`, `musl-dev`,
   `linux-headers` and `autoconf`. The Alpine packages are not pinned:
   `components.txt` records them.
2. It fetches the tag, checks that it is the pinned commit, writes the
   git archive of the commit, and extracts the archive to build it.
3. It runs `autoconf`, `./configure --enable-openssl --disable-readline
   --disable-libwrap` with `LDFLAGS=-static`, and `make socat`.
   `SOURCE_DATE_EPOCH` (the time of the commit) gives the date in the
   version line.
4. It strips `socat`, checks that it is static, that it reports
   `socat version 1.8.1.3` and that it copies STDIN to STDOUT, and writes
   the archive.
5. It reads the map that GNU ld writes for the link of `socat`
   (`scripts/link-inputs.py`), and writes `linked.txt`.

`check.sh` runs on the runner after the build: the member of the archive,
`check-static.sh` of podcrates, `-V` (socat has no `--version`), a copy
from STDIN to STDOUT, a copy through a UNIX socket, `-V` in a `scratch`
container with no network (`docker import` of the archive; the step is
skipped with a message when there is no `docker` command), and
`scripts/pkg.py linked` on `linked.txt`.

## Licence

socat is GPL-2.0-only (`COPYING` of the source), with a permission to
link OpenSSL (`COPYING.OpenSSL`). This build links OpenSSL 4.1.1
(Apache-2.0); its tarball is a source asset. The git
archive of the commit is an asset: it is the exact source of the binary.
The binary also links musl (MIT) and the runtime of GCC (`libgcc.a`,
`libgcc_eh.a`, `crtbeginS.o`, `crtendS.o`): the GCC Runtime Library
Exception 3.1 allows their static link with no condition on the source
(`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
