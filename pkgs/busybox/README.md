# busybox

BusyBox 1.38.0, the shell and the core tools in one binary, fully static
with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). The configuration is `defconfig` with
`CONFIG_STATIC=y`. It has each applet of `defconfig`, `tc` (with
ingress) included.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.38.0`, or
`1.38.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `busybox-RELEASE-linux-ARCH.tar.gz` | `./bin/busybox` |
| `busybox-RELEASE-linux-ARCH.config` | the `.config` of the build |
| `busybox-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `busybox-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `busybox-1.38.0.tar.bz2` | the release tarball of upstream |
| `busybox-1.38.0.tar.bz2.sig` | its signature by the release key of BusyBox |
| `tc-cbq-linux-6.8.patch` | the patch of `tc` (`patches/` of the recipe) |

The archive holds no links of the applets. Run an applet as
`busybox APPLET`, or make the links with `busybox --install -s DIR`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `make`, `musl-dev`,
   `linux-headers` and `perl`. The Alpine packages are not pinned:
   `components.txt` records them.
2. It downloads the tarball and its signature. It checks the SHA-256 of
   `pkg.toml` and the signature by
   `C9E9416F76E610DBD09D040F47B70C55ACC9965B` (`keys/`), the key of
   Denys Vlasenko, the maintainer of BusyBox. The key comes from
   <https://busybox.net/~vda/vda_pubkey.gpg>.
3. It fetches the tag `1_38_0` of <https://git.busybox.net/busybox>,
   checks that it is the commit
   `fc71374dfccd46448c62947269a35f1420d7ee28`, and checks that each file
   of the commit has the same bytes in the tarball. The tarball has no
   `.gitignore` files.
4. It applies `patches/tc-cbq-linux-6.8.patch`: Linux 6.8 removed the
   CBQ definitions from `<linux/pkt_sched.h>`, and `tc.c` does not
   compile with them gone. The patch adds the definitions of Linux 6.7
   that `tc.c` uses, when the header has none. The patch tells how to
   reproduce the fault. It runs `make defconfig`, and sets
   `CONFIG_STATIC=y`, `CONFIG_TC=y` and `CONFIG_FEATURE_TC_INGRESS=y`. On i686 it sets `SHA1_HWACCEL` and
   `SHA256_HWACCEL` off: the SHA-NI assembly of x86-32 has relocations in
   `.text`, which the PIE link refuses. It runs `make`. `SOURCE_DATE_EPOCH` (the time of
   the commit) gives the date in the banner.
5. It strips `busybox`, checks that it is static, that it reports
   `BusyBox v1.38.0`, that its shell runs and that it has `tc`, and writes the archive and
   the `.config`.
6. It reads the map that `scripts/trylink` of BusyBox writes for the link
   (`busybox_unstripped.map`, by `scripts/link-inputs.py`), and writes
   `linked.txt`.

`check.sh` runs on the runner after the build: the member of the archive,
`CONFIG_STATIC=y`, `CONFIG_TC=y` and `CONFIG_FEATURE_TC_INGRESS=y` in the `.config`, `check-static.sh` of podcrates,
`--version`, a loop of the shell, `sort`, `tr`, `sha256sum`, `wget`
and the usage of `tc`,
`--version` and the shell in a `scratch` container with no network
(`docker import` of the archive; the step is skipped with a message when
there is no `docker` command), and `scripts/pkg.py linked` on
`linked.txt`.

## Licence

BusyBox is GPL-2.0-only (`LICENSE` of the source). The tarball, its
signature and the patch are assets: they are the exact source of the binary. The
binary also links musl (MIT) and the runtime of GCC (`libgcc.a`,
`libgcc_eh.a`, `crtbeginS.o`, `crtendS.o`): the GCC Runtime Library
Exception 3.1 allows their static link with no condition on the source
(`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
