# git

git 2.56.1 with `git-remote-https` and `git-http-push`, fully static
with musl for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). libcurl (with HTTP/2 by nghttp2), Mbed
TLS, zlib and expat are in the static link.
The archive is relocatable: git finds `libexec/git-core` and
`share/git-core` relative to its binary (`RUNTIME_PREFIX`), so it runs
from any directory.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`2.56.1`, or
`2.56.1.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `git-RELEASE-linux-ARCH.tar.gz` | `./bin/git` (and `scalar`, `git-shell`, `git-upload-pack`, `git-receive-pack`, `git-upload-archive`), `./libexec/git-core/` (`git-remote-http`, `git-remote-https`, `git-remote-ftp(s)`, `git-http-fetch`, `git-http-push`, `git-imap-send`, `git-daemon`, `git-http-backend` and the shell helpers), `./share/git-core/templates/` |
| `git-RELEASE-linux-ARCH.linked.txt` | each input file of each static link, its owner, its licence and its source asset |
| `git-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `git-2.56.1.tar.xz`, `git-2.56.1.tar.sign` | the tarball of git, and the signature of the uncompressed tar by Junio C Hamano |
| `zlib-1.4.tar.xz`, `zlib-1.4.tar.xz.asc` | zlib and its signature by Mark Adler |
| `mbedtls-3.6.8.tar.bz2` | Mbed TLS 3.6 (LTS); upstream signs no tarball |
| `nghttp2-1.71.0.tar.xz`, `nghttp2-1.71.0.tar.xz.asc` | nghttp2 and its signature by Tatsuhiro Tsujikawa |
| `expat-2.11.0.tar.xz`, `expat-2.11.0.tar.xz.asc` | expat and its signature by Sebastian Pipping |
| `curl-8.23.0.tar.xz`, `curl-8.23.0.tar.xz.asc` | curl and its signature by Daniel Stenberg |

## Use

Unpack the archive into a directory, and run `DIR/bin/git`. Put
`DIR/bin` in `PATH` as an option. `git` and each ELF program need no file of the host.

Scripts (T-022, `scripts.txt` of this directory): the commands of
`libexec/git-core` in POSIX sh (`git submodule`, `git mergetool`, `git
difftool`, `git filter-branch`, `git merge -s octopus` and `-s resolve`,
`git merge-one-file`, `git quiltimport`, `git request-pull`, `git help
--web`) need `/bin/sh` and the POSIX tools (`sed`, `awk` and others) on
the host. The static `busybox` or `dash` of this repository can supply
them. The sample hooks of `share/git-core/templates/hooks` are data: git
does not run a file with the name `*.sample` (`fsmonitor-watchman.sample`
is in Perl). The build has no Perl and no Python, and it removes the
stubs of the commands in Perl or Python: `git send-email`, `git svn`,
`git cvsserver`, `git p4`, `git instaweb`, `git archimport`, `git
cvsimport` and `git cvsexportcommit` are not git commands.

The CA certificates for HTTPS: libcurl reads each file of the directory
`/etc/ssl/certs` of the host (the CA path of the build), and Mbed TLS
reads each certificate of each file in it. Alpine, Debian, Ubuntu,
Fedora and Arch Linux have this directory. On a host with another path,
set the CA file or directory with one of:

* `GIT_SSL_CAINFO=/path/to/ca-bundle.crt` (or `git config
  http.sslCAInfo`);
* `GIT_SSL_CAPATH=/path/to/dir` (or `git config http.sslCAPath`).

When `/etc/ssl/certs` is not on the host, set `GIT_SSL_CAPATH`: libcurl
stops when it cannot read the CA path.

git reads the system configuration from `/etc/gitconfig`.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `musl-dev`, `make`, `perl`
   and `linux-headers`. The Alpine packages are not pinned:
   `components.txt` records them. No library of Alpine but musl and the
   runtime of GCC is in the link.
2. It downloads the tarball of git and its signature, checks the SHA-256
   and the signature of the uncompressed tar by
   `96E07AF25771955980DAD10020D04E5A713660A7` (`keys/`; a signing subkey
   of the key signs). It fetches the tag `v2.56.1`, checks that it is the
   commit `03b41523c576f26ad34085378717a0c1b287470f`, and checks that each
   file of the commit has the same bytes in the tarball.
3. For each `[[dep]]` (zlib, nghttp2, expat, Mbed TLS, curl), it
   downloads the tarball and checks its SHA-256. For zlib, nghttp2,
   expat and curl, it checks the signature by
   the signer of `pkg.toml` (`keys/SIGNER.asc`). Mbed TLS signs no
   tarball. `scripts/pkg.py env` gives no signature of a dep: `build.sh`
   reads it from `/recipe/pkg.toml`.
4. It builds the static libraries into `/work/deps/NAME`: zlib
   (`--static`), nghttp2 (`--enable-lib-only`), expat, Mbed TLS (`MBEDTLS_THREADING_PTHREAD`, the generated
   files of the tarball) and libcurl (`--disable-shared`, Mbed TLS, zlib,
   nghttp2 for HTTP/2, the CA path `/etc/ssl/certs`, only the protocols of git: HTTP, FTP,
   IMAP, FILE).
5. It runs `make all strip install` of git with `RUNTIME_PREFIX`,
   `gitexecdir=libexec/git-core`, `SKIP_DASHED_BUILT_INS`, `NO_GETTEXT`,
   `NO_PERL`, `NO_PYTHON`, `NO_TCLTK`, `NO_RUST`, `NO_OPENSSL`,
   `EXPATDIR` (expat for `git-http-push`), `NO_REGEX` (the regex of `compat/`: musl has no
   `REG_STARTEND`), and `LDFLAGS=-static -Wl,-Map=/work/maps/`. It
   removes each stub of a command in Perl or Python (a sh script that
   only writes "git was built without support").
6. It checks that each ELF file is static, that `git` reports
   `git version 2.56.1` and finds its exec path, that libcurl has
   `HTTP2`, that `git-remote-https` runs and has nghttp2, and that
   `git-http-push` runs. It writes the archive.
7. Each ELF file of the archive is a link of the build: one name of its
   hard links has a map of GNU ld. `scripts/link-inputs.py` reads each
   map, and `linked.txt` gives each input file: the owner `git` (the tree
   of the tarball), `dep:NAME` (`/work/deps/NAME`) or `apk:NAME`.

`check.sh` runs on the runner after the build: the members of the
archive, `check-static.sh` of podcrates on each ELF file, `--version`,
`--exec-path`, `git init`, `commit`, `ls-remote` and `clone` over
`file://`, `git fsck`, the usage of `git-remote-https` and nghttp2 in it, the usage of
`git-http-push`, and `git ls-remote` of
`https://github.com/git/git.git` (libcurl offers `h2` in ALPN). When the runner has no
network to github.com, the test over HTTPS does not run; a failure of
TLS (a certificate) stops the check. It runs `--version`, `--exec-path`
and `git init` in a `scratch` container with no network, and
`scripts/pkg.py linked` on `linked.txt`. With no `docker`, the test in a
`scratch` container does not run, and `check.sh` writes a message.

## Licence

git is GPL-2.0-only. Parts of its source are LGPL-2.1-or-later (`xdiff`,
`compat/regex`) or BSD (`reftable`, `sha1collisiondetection`); the
tarball of git is their source and an asset. zlib (Zlib), nghttp2
(MIT), expat (MIT), Mbed TLS (`Apache-2.0 OR GPL-2.0-or-later`) and curl
(curl) come from the pinned
tarballs of `[[dep]]`; each tarball (and its signature) is an asset.
musl is MIT. The binaries also link the runtime of GCC (`libgcc.a`,
`libgcc_eh.a`): the GCC Runtime Library Exception 3.1 allows their
static link with no condition on the source (`[[exception]]` of
`pkg.toml`).

The TLS library is Mbed TLS, not OpenSSL. OpenSSL 3 is Apache-2.0 only,
and the FSF holds that Apache-2.0 is not compatible with GPL-2.0. git is
GPL-2.0-only and has no exception for OpenSSL, and this release links
the TLS library statically into `git-remote-http` and `git-imap-send`.
Mbed TLS has the alternative GPL-2.0-or-later, which is compatible with
git.

The recipe is of this repository (0BSD).
