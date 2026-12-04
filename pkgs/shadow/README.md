# shadow

shadow 4.20.4, fully static with musl, for a Linux host (amd64, arm64, i686, armv7, armv6, riscv64,
ppc64le, s390x, loongarch64):
`chage`, `chfn`, `chgpasswd`, `chpasswd`, `chsh`, `faillog`, `getsubids`,
`gpasswd`, `groupadd`, `groupdel`, `groupmod`, `grpck`,
`grpconv`, `grpunconv`, `login`, `newgidmap`, `newgrp` (and the link
`sg`), `newuidmap`, `newusers`, `nologin`, `passwd`, `pwck`, `pwconv`,
`pwunconv`, `su`, `useradd`, `userdel`, `usermod` and `vipw` (and the
link `vigr`). They link libacl 2.4.0 (libattr 2.6.0 is built for its headers), each built from
its pinned tarball of upstream. The archive holds no set-user-ID bit:
give it to `passwd`, `su`, `newgrp`, `chsh`, `chfn`, `chage`, `gpasswd`,
`newuidmap` and `newgidmap` (`chmod 4755`, owner root) when the host
needs them.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`4.20.4`, or
`4.20.4.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `shadow-RELEASE-linux-ARCH.tar.gz` | `./bin/chage`, `./bin/chfn`, `./bin/chgpasswd`, `./bin/chpasswd`, `./bin/chsh`, `./bin/faillog`, `./bin/getsubids`, `./bin/gpasswd`, `./bin/groupadd`, `./bin/groupdel`, `./bin/groupmod`, `./bin/grpck`, `./bin/grpconv`, `./bin/grpunconv`, `./bin/login`, `./bin/newgidmap`, `./bin/newgrp`, `./bin/newuidmap`, `./bin/newusers`, `./bin/nologin`, `./bin/passwd`, `./bin/pwck`, `./bin/pwconv`, `./bin/pwunconv`, `./bin/su`, `./bin/useradd`, `./bin/userdel`, `./bin/usermod`, `./bin/vipw`, `./bin/sg`, `./bin/vigr` |
| `shadow-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `shadow-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: the tarball of upstream (or the git
archive of the commit of the tag) and its signature, and the source of each `[[dep]]` of `pkg.toml` (attr, acl).

## Features

On: shadow passwords and groups, subordinate user and group IDs
(`/etc/subuid`, `/etc/subgid`, `newuidmap`, `newgidmap`, `getsubids`),
ACLs and extended attributes (`useradd -m` and `usermod -m` copy them),
the hashes SHA-512, SHA-256, MD5 and bcrypt (`crypt` of musl), `--root`
and `--prefix`, `su`, `login`, `--version` (a patch of this recipe:
`patches/shadow-4.20.4-version-1.patch` and `-2.patch`; two files, each under 500 lines).
Off: PAM (a static program cannot load a PAM module: the programs use
`/etc/login.defs` and `/etc/shadow` directly), yescrypt (musl has no
yescrypt: a hash `$y$` of a host with libxcrypt does not verify), audit,
SELinux, tcb, Btrfs subvolumes for homes, the cache flush of nscd and
sssd stays (it runs the program of the host), NLS, the manual pages.

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It checks the SHA-256 of the tarball and its signature by `A9348594CE31283A826FBDD8D57633D441E25BB5` (Alejandro Colomar, the maintainer of shadow; the signing subkey is `4BB26DF6EF466E6956003022EB89995CC290C2A9`; the key comes from keys.openpgp.org), the tag `4.20.4` of github.com/shadow-maint/shadow at the commit of `pkg.toml`, and that each file of the commit has the same bytes in the tarball (but the catalogs of `po/` and `man/po/`, which `make dist` writes again, and `README` and files of `tests/`: links in git, regular files in the tarball). It applies the patches, builds libattr and libacl, runs `configure` and `make` with `-all-static`, strips each program, checks that it is static and the version. It writes `linked.txt` from the maps of GNU ld.

`check.sh` runs after the build: the members of the archive, `check-static.sh` of podcrates, `--version` of each program, `groupadd`, `useradd`, `chpasswd`, `usermod`, `passwd -S` and `userdel` in a new root directory (as root), `useradd --version` in a `scratch` container, and `scripts/pkg.py linked`.

## Licence

shadow is BSD-3-Clause (some files are GPL-2.0-or-later); libacl and libattr are LGPL-2.1-or-later. Their tarballs and the patches are source assets. The binaries also link musl (MIT) and the runtime of GCC: the GCC Runtime Library Exception 3.1 allows its static link with no condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of T-016.
