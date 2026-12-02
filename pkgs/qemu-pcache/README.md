# qemu-pcache

A test build for podvm (COORD-282, `PodUtils/podvm#727`): the user-mode
emulators of QEMU 11.1.3 for nine targets, with the persistent translation
cache of podvm (`QEMU_PCACHE=DIR`), and `qemu-img`, static-pie with musl,
for an amd64 host. It is not a release: podvm measures it first. The
workflow artifact `assets` of a dry run of `release.yml` holds the build.

## Assets

For the host `amd64` and the release RELEASE (`11.1.3`):

| Asset | Member |
| --- | --- |
| `qemu-TARGET-RELEASE-linux-amd64.tar.gz` | `./bin/qemu-TARGET`, TARGET one of aarch64, arm, riscv64, loongarch64, ppc64le, ppc64, s390x, i386, x86_64 |
| `qemu-img-RELEASE-linux-amd64.tar.gz` | `./bin/qemu-img` |
| `qemu-data-RELEASE-linux-amd64.tar.gz` | `./share/qemu` |
| `qemu-pcache-RELEASE-linux-amd64.linked.txt` | each input file of the static link |
| `qemu-pcache-RELEASE-linux-amd64.components.txt` | each package of Alpine in the build |

The source: the tarball of upstream and its signature, glib, libslirp,
libaio (as in `pkgs/qemu`), and each patch of `patches/`. configure
fetches no subproject for user-mode targets.

## Build

`build.sh` runs the `build.sh` of `pkgs/qemu` (`/pkgs/qemu/build.sh` in
the container) with the `pkg.toml` of this directory. That build checks
the tarball, its signature and the commit, then applies each patch of
`patches` (`PKG_PATCHES`) in order with `git apply`, then builds the
targets of `pkg.toml`.

## The patches

The patches come from `PodUtils/podvm`, branch `wip/qemu-patches`, commit
`48dc84f1d797bc6529cd4d3a9cd2537482bcb3fa`, directory
`patches/qemu-11.1.3/warm/` (podvm `T-2127`). They are vendored with the
same bytes: a patch can have more than 500 lines. The cache works on an
x86_64 host only (0010). Reproduce a file:

```sh
git fetch https://github.com/PodUtils/podvm.git 48dc84f1d797bc6529cd4d3a9cd2537482bcb3fa
git show FETCH_HEAD:patches/qemu-11.1.3/warm/NAME.patch | sha256sum
```

| SHA-256 | Patch |
| --- | --- |
| `a3fd8198e889c308b8040fc8fd94f2b039f20dc2e4c5fd00d1dd9be67a1e5b9a` | `0001-tcg-movable-TB-code-for-a-persistent-translation-cac.patch` |
| `2f8808dc5323b7131339cf7dc2bfff0c4a3f91cd5bdd2014eeefadfe8f5eeb9b` | `0002-accel-tcg-persistent-translation-cache-for-user-mode.patch` |
| `a226b31cb9708b5e955c439de5986091cf2df2d835668a12bb9d9fe2e549b830` | `0003-linux-user-hooks-and-a-stable-guest-layout-for-the-t.patch` |
| `56c48382c327e9b34c0adb7d9f4563d14b90dade8a784e20c08da3ecd84e01a5` | `0004-accel-tcg-enlarge-the-TB-jump-cache-to-64K-entries.patch` |
| `0a860a48056f86e0dfb11b92a6f1cf040059c7d676a79a88822ac5ce1cdde7ad` | `0005-accel-tcg-skip-the-can_do_io-stores-in-user-only-bui.patch` |
| `48429976f99989d7ac600bf32ac88e11170fddb8e3d6b1af3275aac7120978a3` | `0006-linux-user-accel-tcg-no-translation-cache-with-TCG-p.patch` |
| `b322074c5fe5550d92b5998f049e1579f666829ea0c204d3909688304d72569b` | `0007-accel-tcg-pcache-one-writer-at-a-time-and-no-check-t.patch` |
| `3cf21b155dbd0521f9cbd68c24058dd7eb6feed903430a1cc9554bb3dbbad7cc` | `0008-linux-user-mmap-keep-MAP_FIXED_NOREPLACE-for-the-hos.patch` |
| `ed5efa2ba788db8066532014f02b8e584cc6452055ded24fc2bd948969cea166` | `0009-tcg-x86_64-no-pc-relative-encoding-of-a-constant-wit.patch` |
| `e3160f79fa9d13b6f0af0b8362562eab31cdceddfbf6faf0088dde807553c915` | `0010-accel-tcg-pcache-x86_64-hosts-only-and-a-private-cac.patch` |
| `cb7d1aaa7ebb11da6d4bbb3a21738a5b706a9c57d5b7c207b3d00f82a973e814` | `0011-linux-user-keep-the-QEMU_PCACHE-variables-away-from-.patch` |
| `89adbbbd5c7612353b6b5a52b0e912dcbd6bff83409a0613295af6f03687d85b` | `0012-accel-tcg-pcache-a-size-cap-with-a-reset-of-the-whol.patch` |
| `d106d07df0dfd4f6d90c5415ac0290ea8ee18270b3cd5d6ed473a0aceea64fc7` | `0013-accel-tcg-pcache-target-riscv-position-independent-b.patch` |
| `b7ed3ee7aebf020a703902c4e5bc5f1870b50b69bf95716210151fc9cb3954a8` | `0014-accel-tcg-pcache-the-guest-bytes-in-each-key-CF_PCRE.patch` |

## Check

`check.sh`: the member, `check-static.sh` and the version of each
emulator and of `qemu-img`. Then `qemu-x86_64` runs the static `qemu-img`
of the build, and `qemu-aarch64` runs the static arm64 `qemu-img` of the
release `qemu-11.1.3.1` (pinned by its SHA-256): create, info, convert and
check of a qcow2 image. Each runs four times: with `QEMU_PCACHE` unset,
with an empty cache, with the warm cache, and with
`QEMU_PCACHE_VERIFY=1`. Each output must be the same, and the cache must
hold files. Then `scripts/pkg.py linked`.

## Licence

QEMU is GPL-2.0-only; each patch has the licence of the files that it
changes. The recipe is of this repository (0BSD); the build of
`pkgs/qemu` keeps the notice of hermeticbuild (`pkgs/qemu/LICENSE.hermeticbuild`).
