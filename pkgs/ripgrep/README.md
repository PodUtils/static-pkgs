# ripgrep

ripgrep 16.0.0 (`rg`), the recursive search tool, fully static with musl
(static-pie) for a Linux host (each of `hosts` in `pkg.toml`).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`16.0.0`, or
`16.0.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `ripgrep-RELEASE-linux-ARCH.tar.gz` | `./bin/rg` |
| `ripgrep-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its crate and licence, and its source asset |
| `ripgrep-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `ripgrep-16.0.0.crate` | the crate of crates.io: the source release of upstream (`cargo package`) |
| `ripgrep-16.0.0-vendor.tar.xz` | `vendor/`: each crate of `Cargo.lock` (`cargo vendor`), with the crates of the workspace of upstream (`grep`, `ignore`, `globset` and the others) |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `rust`, `cargo`, `gcc`, `musl-dev`
   and `make`. The Alpine packages are not pinned: `components.txt`
   records them.
2. It downloads the crate and checks its SHA-256. Upstream signs no
   file. It checks that `.cargo_vcs_info.json` of the crate names the
   commit `669cb4c755db20b26c3af3d923c042ae224c7496`.
3. It fetches the tag `16.0.0` and checks that it is the commit. Each
   file of the commit in the crate has the same bytes, but `Cargo.toml`
   and `Cargo.lock`: `cargo package` writes them for the crate.
   `Cargo.toml.orig` of the crate is `Cargo.toml` of the commit. The
   crate holds no file that is not in the commit, but
   `.cargo_vcs_info.json` and `Cargo.toml.orig`.
4. It runs `cargo vendor --locked`: cargo checks the SHA-256 of each
   crate in `Cargo.lock`. It writes `vendor/` into the source asset (a
   tar with sorted names, owner 0 and the time of the commit). The build
   reads only `vendor/` (`--frozen`).
5. It runs `cargo rustc --release --frozen --bin rg` for the host target
   of Alpine (`x86_64-alpine-linux-musl`, `aarch64-alpine-linux-musl`)
   with `-C target-feature=+crt-static` and the feature `pcre2` (`rg -P`:
   `pcre2-sys` builds PCRE2 from its vendored source, `PCRE2_SYS_STATIC=1`). The build scripts of the host do
   not get this flag. On arm64, jemalloc (`tikv-jemallocator`) takes
   pages up to 64 KiB (`JEMALLOC_SYS_WITH_LG_PAGE=16`), so that `rg` runs
   on a host with 4, 16 or 64 KiB pages.
6. It strips `rg`, checks that it is static and that it reports
   `ripgrep 16.0.0`, and writes the archive.
7. GNU ld writes the map of the link (`-C link-arg=-Wl,-Map=...`; `-C
   save-temps` keeps the objects of rustc). `scripts/link-inputs.py`
   reads it. `cargo-linked.py` gives each file of a crate its crate,
   version and licence (`cargo metadata`, and the JSON messages of
   cargo): the owner `ripgrep`, the source asset `ripgrep-16.0.0.crate`
   (the crate of ripgrep) or `ripgrep-16.0.0-vendor.tar.xz` (a vendored
   crate). Each other file is of a package of Alpine (`apk:rust`: the
   standard library of Rust; `apk:musl-dev`; the runtime of GCC).

`check.sh` runs on the runner after the build: the member of the
archive, `check-static.sh` of podcrates, `--version`, a search in a
temporary tree (with `.gitignore`, a hidden file and `-t rust`),
`--version` in a `scratch` container with no network, and
`scripts/pkg.py linked` on `linked.txt`. With no `docker`, the test in a
`scratch` container does not run, and `check.sh` writes a message.

## Licence

ripgrep is `Unlicense OR MIT`. The column LICENCE of `linked.txt` gives
the licence of each crate of the link, from its `Cargo.toml`: MIT,
Apache-2.0, Unlicense, BSD-3-Clause, alone or as alternatives. jemalloc,
the C library of `tikv-jemalloc-sys`, is BSD-2-Clause. PCRE2, the C
library of `pcre2-sys`, is BSD-3-Clause with the PCRE2 exception. The standard
library of Rust is `Apache-2.0 OR MIT`, musl is MIT. None asks for the
source of a static link. The binary also links the runtime of GCC
(`libgcc.a`, `libgcc_eh.a`, `crtbeginS.o`, `crtendS.o`): the GCC Runtime
Library Exception 3.1 allows their static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
