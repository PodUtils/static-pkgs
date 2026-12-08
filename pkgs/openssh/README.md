# openssh

OpenSSH 10.6p2 (the client, the server and their helpers), fully static
with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64). It links OpenSSL 4.1.1,
zlib 1.4, libedit (the line editor of `sftp`) with ncurses 6.6, and
libfido2 1.17.0 with libcbor 0.15.1 and libudev-zero 1.0.5 (the
built-in FIDO security keys). Each library is built from its pinned
source of upstream. The version of the package is `10.6.2`: the
version form of `pkg.toml` has no letter.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`10.6.2`, or
`10.6.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `openssh-RELEASE-linux-ARCH.tar.gz` | `./bin/ssh`, `scp`, `sftp`, `ssh-add`, `ssh-agent`, `ssh-keygen`, `ssh-keyscan`, `sshd`, `sshd-session`, `sshd-auth`, `sftp-server`, `ssh-keysign`, `ssh-sk-helper` |
| `openssh-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `openssh-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `openssh-10.6p2.tar.gz` and its
signature `.asc`, and the source of each `[[dep]]` of `pkg.toml` (with its
signature when upstream signs it). libcbor and libudev-zero publish no
tarball: their source asset is the git archive of the commit of the tag.

## Use

The programs use the paths of a usual Linux host: `/etc/ssh` for the
configuration and the host keys, `/usr/libexec` for the helpers,
`/var/empty` and the user `sshd` for the privilege separation, and
`/run/sshd.pid`. Put the helpers in `/usr/libexec`, or give their paths
in `sshd_config`:

```
SshdSessionPath /opt/openssh/bin/sshd-session
SshdAuthPath /opt/openssh/bin/sshd-auth
Subsystem sftp /opt/openssh/bin/sftp-server
```

`ssh-agent` and `ssh-keygen` find `ssh-sk-helper` by the environment
variable `SSH_SK_HELPER` when it is not in `/usr/libexec`. `ssh` has the FIDO
support built in.

## Features

On: all key types and ciphers of OpenSSL 4, the compression of zlib, the
line editor of `sftp` (libedit), the FIDO security keys (`sk-ssh-ed25519`,
`sk-ecdsa-sha2-nistp256`; libfido2 finds the devices by `/sys` and
`/dev/hidraw*` with libudev-zero), the seccomp sandbox of `sshd`.

Off: PKCS#11 (a PKCS#11 module is a shared library, and a static program
cannot load it with `dlopen`), PAM, Kerberos (GSSAPI), SELinux, ldns (SSHFP by DNSSEC), the
`xauth` path (X11 forwarding needs `XAuthLocation` in the configuration).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of
`scripts/pkglib.sh`:

1. It runs `apk upgrade` and installs the C toolchain, `perl` (for
   OpenSSL), `cmake` and `samurai`. `components.txt` records the
   packages of Alpine.
2. It checks the SHA-256 of the tarball and its signature by
   `7168B983815A5EEF59A4ADFD2A3F414E736060BA` (Damien Miller,
   `keys/`, from `RELEASE_KEY.asc` of the OpenSSH mirrors). It fetches the
   tag `V_10_6_P2` of `openssh-portable`, checks that it is the commit of
   `pkg.toml`, and checks that each file of the commit has the same bytes
   in the tarball.
3. It builds each `[[dep]]` from its source, after the check of its
   SHA-256 and signature (or the commit of its tag): static libraries in
   `/work/deps/NAME`. `libfido2.pc` gets `Requires.private: libcbor
   libudev zlib` for the static link.
4. It runs `configure` with `--with-security-key-builtin` and the
   libraries above, and `make`. `libfido2.a` has its own `freezero`,
   `recallocarray` and `timingsafe_bcmp` with no declaration in a header:
   the build tells `configure` that the C library has none of them, so
   OpenSSH compiles those of `openbsd-compat`.
5. It strips each program, checks that it is static, that `ssh -V`
   reports the version and OpenSSL 4, that `ssh` has the FIDO key types,
   and that `ssh-keygen` makes an ed25519 key. As root in the container,
   it starts `sshd` on a local port; `ssh` logs in with an ed25519 key and
   `sftp` copies a file by `sftp-server`.
6. It reads the map of GNU ld of each program (`scripts/link-inputs.py`)
   and writes `linked.txt`.

`check.sh` runs after the build: the members of the archive,
`check-static.sh` of podcrates on each program, `ssh -V`, the FIDO key
types, `sshd -t` on a test configuration and, as root with a user
`sshd`, a login of `ssh` to `sshd` on a local port and a copy of `sftp`,
`sshd -V` in a `scratch` container (`ssh` needs a user in `/etc/passwd`), and `scripts/pkg.py linked`.

## Post-quantum

Measured on `openssh-10.6.2.1` (linux-amd64) on 2026-12-08:

* `ssh -Q kex` shows `mlkem768x25519-sha256`,
  `mlkem768nistp256-sha256`, `sntrup761x25519-sha512`, and
  `sntrup761x25519-sha512@openssh.com`.
* `ssh -Q key` shows `ssh-mldsa44-ed25519` and its certificate type
  (hybrid post-quantum host and user key).
* The default `ssh` negotiated `mlkem768x25519-sha256` with the static
  `dropbear` of `dropbear-2026.94.1` on a local port.
  `sntrup761x25519-sha512` also worked there.
* No build option is needed.

## Licence

OpenSSH is under the BSD-style licences of its file `LICENCE`. OpenSSL is
Apache-2.0, zlib is Zlib, libedit is BSD-3-Clause, ncurses is an MIT-style
licence, libfido2 is BSD-2-Clause, libcbor is MIT and libudev-zero is
ISC. The binaries also link musl (MIT) and the runtime of GCC: the GCC
Runtime Library Exception 3.1 allows its static link with no condition on
the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and `scripts/pkgchecklib.sh` are the common
functions of the recipes of T-016.
