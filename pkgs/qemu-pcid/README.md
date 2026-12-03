# qemu-pcid

A test build for podvm (COORD-281, `PodUtils/podvm#726`): the system
emulator of QEMU 11.1.3 for x86_64 guests, with a patch that gives TCG the
PCID of x86, and `qemu-img` and the firmware, static-pie with musl, for
the hosts amd64 and arm64. It is not a release: podvm measures it first.
The workflow artifact `assets` of a dry run of `release.yml` holds the
build.

## Assets

For each host ARCH and the release RELEASE (`11.1.3`):

| Asset | Member |
| --- | --- |
| `qemu-system-x86_64-RELEASE-linux-ARCH.tar.gz` | `./bin/qemu-system-x86_64` |
| `qemu-img-RELEASE-linux-ARCH.tar.gz` | `./bin/qemu-img` |
| `qemu-data-RELEASE-linux-ARCH.tar.gz` | `./share/qemu` |
| `qemu-pcid-RELEASE-linux-ARCH.linked.txt` | each input file of the static link |
| `qemu-pcid-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source: the tarball of upstream and its signature, the subprojects
that configure fetched (dtc), glib, libslirp, libaio (as in `pkgs/qemu`),
and the patch.

## Build

`build.sh` runs the `build.sh` of `pkgs/qemu` with the `pkg.toml` of
this directory: the checks of the tarball, then `git apply` of the patch,
then the target `x86_64-softmmu`.

## The patch

`patches/qemu-11.1.3-tcg-pcid.patch` (+399/-11 lines in 9 files, podvm
`T-2129`) is the block `qemu-11.1.3-tcg-pcid.patch` of the body of
`PodUtils/podvm#726`, with the same bytes, SHA-256
`eb094e1d1ec8acafdd1465c6dca09bf5d82725138963b3a2675fa4bcad1a79e9`. It adds 16 saved TLB contexts with their
jump caches, swapped by pointer (`tlb_switch_context`), and for x86 the
CPUID bit PCID, the rules of CR4.PCIDE and the NOFLUSH bit 63 of CR3.
INVPCID stays off. The patch has more than 500 lines: it is vendored with
the same bytes. Reproduce it: take the lines between ```diff and the
next ``` of the issue body, then `sha256sum`.

## Check

`check.sh`: the member, `check-static.sh` and the version of
`qemu-system-x86_64` and `qemu-img`; the firmware; KVM in `-accel help` (amd64).
QMP `query-cpu-model-expansion` of the CPU model `max` under TCG gives
`pcid` true, and false for the `qemu-system-x86_64` of `qemu-11.1.3.1`
(pinned by its SHA-256). Four boots with `-smp 4` run until the time
limit: `q35`, `q35` with `qboot.rom`, `-cpu max`, and
`-cpu max,svm=on` with `qboot.rom`. Then `scripts/pkg.py linked`.

## Licence

QEMU is GPL-2.0-only; the patch has the licence of the files that it
changes. The recipe is of this repository (0BSD); the build of
`pkgs/qemu` keeps the notice of hermeticbuild
(`pkgs/qemu/LICENSE.hermeticbuild`).
