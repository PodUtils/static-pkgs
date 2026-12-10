# uml-utilities

uml-utilities 20070815, the host tools of User-Mode Linux (UML), with
the patches of Debian, fully static with musl, for a Linux host (each
of `hosts` in `pkg.toml`): `uml_mconsole`, `uml_moo`, `uml_mkcow`,
`tunctl` and `uml_switch`. They need no library and no file at run
time.

Why it is here: GitHub #42. A launcher of UML machines checkpoints a
machine with `uml_mconsole` (`sysrq s`, `stop`, `go`) and merges a COW
file with `uml_moo`, on hosts with no apt (an Alpine host, a scratch
container, a podvm `uml` tier). podos owns the UML kernels
(PodUtils/podos#46); static-pkgs builds the static tools of PodUtils
(AGENTS.md section 1), thus this package.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE
(`20070815`, or `20070815.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `uml-utilities-RELEASE-linux-ARCH.tar.gz` | `./bin/uml_mconsole`, `./bin/uml_moo`, `./bin/uml_mkcow`, `./bin/tunctl`, `./bin/uml_switch` |
| `uml-utilities-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `uml-utilities-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `uml_utilities_20070815.tar.bz2`
(upstream), `uml-utilities_20070815.4-2.1.debian.tar.xz` (Debian), and
each patch of `patches/`.

## Use and run-time needs

Each program prints `PROGRAM (uml-utilities) 20070815` for `-V` or
`--version` (the only argument).

| Program | Use | Needs at run time |
| --- | --- | --- |
| `uml_mconsole UMID [COMMAND...]` | sends a command (`version`, `sysrq s`, `stop`, `go`, `config`, `halt`, ...) to the management console of a UML machine; with no command, reads commands on standard input | the socket `~/.uml/UMID/mconsole` (or `/tmp/uml/UMID/mconsole`, or a path to the socket); the user of the machine. No root. |
| `uml_mkcow [-f] COW BACKING` | makes a COW file (version 3) of a backing file | read access to BACKING; no root |
| `uml_moo [-d] [-b BACKING] COW [OUT]` | merges a COW file and its backing file into OUT, or (`-d`) into the backing file | read access to the COW and its backing file (write access for `-d`). The mtime and the size of the backing file must be those in the COW header (`cp -p` keeps the mtime). No root. |
| `tunctl [-b] [-u USER] [-g GROUP] [-t NAME]`, `tunctl -d NAME` | makes a persistent tap device for a user, or removes it | `/dev/net/tun` and `CAP_NET_ADMIN`: root, or root of a user namespace in its network namespace (`unshare -rn`) |
| `uml_switch [-unix CTL] [-hub] [-tap TAP] [-daemon]` | a virtual Ethernet switch (or hub) for the daemon transport of UML (`ethN=daemon,,unix,CTL`) | write access to the directory of the control socket. `-tap` needs a tap device of the user (`tunctl -u USER`). No root. |

`uml_net` is not in the archive: it is setuid root by design (UML runs
it to configure the host network). The package has no setuid file.

## Patches

Each patch file starts with its reason and a reproducer.

1. `debian/patches/fix-build-gcc14-2.patch` of Debian 20070815.4-2.1
   (`moo/cow_sys.h`: an `unsigned long long` size; GCC 14 refuses
   `__u64 *` for it where `__u64` is `unsigned long`, as on ppc64le).
   Debian's `fix-build-gcc14.patch` changes `umlfs/` only: not applied.
2. `uml_mconsole-no-readline.patch`: no GNU readline (GPL-3.0-or-later,
   not compatible with GPL-2.0-only in one static binary). The
   interactive mode reads lines with `fgets`, with the same prompt and
   no history or line editing.
3. `uml_switch-string-h.patch`: `#include <string.h>` (GCC 14 and later
   refuse an implicit declaration).
4. `version-option.patch`: `-V` and `--version` in the five programs.
5. `uml_moo-bitmap-bytes.patch`: `uml_moo` reads the COW bitmap one byte
   at a time, as the ubd driver of the UML kernel. Before, it read
   `unsigned long` words: wrong on a big-endian host (s390x), and a read
   past the buffer when the bitmap length is not a multiple of the word.
6. `uml_mconsole-bounds.patch`: three buffer overflows (a machine name of
   11 or more characters, a `NAME:` prefix of 128 characters, a command
   of spaces only).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh` and `scripts/pkglib2.sh`.

1. It downloads the release tarball of upstream and checks its SHA-256.
   Upstream has no tag and no signature: `pkg_source_tarball` of
   `scripts/pkglib2.sh` gets this source with no tag (the owner,
   2026-12-03). It downloads the Debian tarball (snapshot.debian.org)
   and checks its SHA-256 (the SHA-256 of the signed `.dsc` of Debian).
2. It applies the Debian patch, then the patches of `pkg.toml` in order.
3. It runs `make` with `-static` in `lib/` (`libuml.a`), `moo/`,
   `tunctl/`, `uml_switch/` (with `-DTUNTAP`: the option `-tap`) and
   `mconsole/`. GNU ld writes the map of each link.
4. It strips the binaries, checks that they are static, their versions,
   and a merge of an empty COW file. It writes `linked.txt` from the maps
   of GNU ld.

Not built: `jail/`, `jailtest/`, `humfsify/`, `port-helper/`, `uml_net/`
(setuid), `watchdog/`, `umlfs/` (FUSE 2), and the scripts of `honeypot/`,
`gdbbot/`, `gdb/` and `umlgdb/`. Ask in an issue for one of them.

`check.sh` runs after the build. `umltest.py` (python3) is the other
side of each test:

* the members of the archive, `check-static.sh` of podcrates, `-V` and
  `--version` of each program;
* `uml_mkcow` makes a COW file of a 64 KiB file, and refuses to
  overwrite it with no `-f`; `umltest.py cow-write` writes two sectors
  into the COW file as the ubd driver does (the header is big-endian,
  bit N of the bitmap is bit N mod 8 of byte N / 8); `uml_moo -b`
  merges into a new file, `uml_moo -d -b` into a copy of the backing
  file; each result must be the expected file;
* `uml_mconsole` against a fake mconsole socket (`umltest.py mconsole`,
  the protocol version 2 of `arch/um/drivers/mconsole.h`: the magic
  `0xcafebabe`, the request and the reply in the byte order of the
  host): `version` by the UMID (`~/.uml/test/mconsole`) and by the path
  of the socket, a reply in two parts (`help`), an error (`ERR`, exit
  1), `sysrq s`, and `stop`, `go`, `mconsole-version` and `version` on
  standard input;
* `uml_switch` with three ports (`umltest.py switch`, the request of
  version 3 and abstract socket names, as the daemon transport of UML):
  a broadcast goes to the two other ports; a frame to a learned MAC goes
  to its port alone; at `SIGINT` it removes its control socket;
* `tunctl -b -t umltest0` and `tunctl -d umltest0` in `unshare -rn`
  (skipped when the host cannot make a user namespace or has no
  `/dev/net/tun`);
* `uml_moo --version` in a `scratch` container, and `scripts/pkg.py
  linked`.

No UML kernel boots in the check: a boot of a podos UML kernel with
`umid=` is a test for podos or for the launcher.

## Licence

uml-utilities is GPL-2.0-only (`COPYING` of the source, GPL version 2;
each source file says "Licensed under the GPL"). The Debian patch is a
part of the Debian source package of uml-utilities. The tarball of
upstream, the Debian tarball and each patch are source assets. The
binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime
Library Exception 3.1 allows its static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe (`build.sh`, `check.sh`, `umltest.py`, the patches of
`patches/`) is of this repository (0BSD).
