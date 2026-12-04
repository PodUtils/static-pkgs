# fd

fd 10.5.2, the tool that finds files, fully static with musl
(static-pie) for a Linux host (each of `hosts` in `pkg.toml`).

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`10.5.2`, or
`10.5.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `fd-RELEASE-linux-ARCH.tar.gz` | `./bin/fd` |
| `fd-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its crate and licence, and its source asset |
| `fd-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `fd-find-10.5.2.crate` | the crate `fd-find` of crates.io: the source release of upstream (`cargo package`) |
| `fd-10.5.2-vendor.tar.xz` | `vendor/`: each crate of `Cargo.lock` (`cargo vendor`) |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `rust`, `cargo`, `gcc`, `musl-dev`
   and `make`. The Alpine packages are not pinned: `components.txt`
   records them.
2. It downloads the crate and checks its SHA-256. Upstream signs no
   file. It checks that `.cargo_vcs_info.json` of the crate names the
   commit `b2a287b3993768e0ec52f0852916917f23fb2a38`.
3. It fetches the tag `v10.5.2` and checks that it is the commit. Each
   file of the commit in the crate has the same bytes, but `Cargo.toml`:
   `cargo package` writes it for the crate. `Cargo.toml.orig` of the
   crate is `Cargo.toml` of the commit. The crate holds no file that is
   not in the commit, but `.cargo_vcs_info.json` and `Cargo.toml.orig`.
4. It runs `cargo vendor --locked`: cargo checks the SHA-256 of each
   crate in `Cargo.lock`. It writes `vendor/` into the source asset (a
   tar with sorted names, owner 0 and the time of the commit). The build
   reads only `vendor/` (`--frozen`).
5. It runs `cargo rustc --release --frozen --bin fd` for the host target
   of Alpine (`x86_64-alpine-linux-musl`, `aarch64-alpine-linux-musl`)
   with `-C target-feature=+crt-static` and the default features of fd
   (jemalloc, completions). The release profile of upstream has `lto =
   true` and `codegen-units = 1`. The build scripts of the host do not
   get the flag. On arm64, jemalloc (`tikv-jemallocator`) takes pages up
   to 64 KiB (`JEMALLOC_SYS_WITH_LG_PAGE=16`), so that `fd` runs on a
   host with 4, 16 or 64 KiB pages.
6. It strips `fd`, checks that it is static and that it reports
   `fd 10.5.2`, and writes the archive.
7. GNU ld writes the map of the link (`-C link-arg=-Wl,-Map=...`; `-C
   save-temps` keeps the objects of rustc). `scripts/link-inputs.py`
   reads it. `cargo-linked.py` (the same file as in `pkgs/ripgrep/`)
   gives each file of a crate its crate, version and licence (`cargo
   metadata`, and the JSON messages of cargo): the owner `fd`, the source
   asset `fd-find-10.5.2.crate` (the crate of fd) or
   `fd-10.5.2-vendor.tar.xz` (a vendored crate). Each other file is of a
   package of Alpine (`apk:rust`: the standard library of Rust;
   `apk:musl-dev`; the runtime of GCC).

`check.sh` runs on the runner after the build: the member of the
archive, `check-static.sh` of podcrates, `--version`, a search in a
temporary tree (a pattern, `-HI`, `-e rs`, `-t d`, with `.gitignore` and
a hidden file), `--version` in a `scratch` container with no network,
and `scripts/pkg.py linked` on `linked.txt`. With no `docker`, the test
in a `scratch` container does not run, and `check.sh` writes a message.

## Licence

fd is `MIT OR Apache-2.0`. The column LICENCE of `linked.txt` gives the
licence of each crate of the link, from its `Cargo.toml`: MIT,
Apache-2.0, Unlicense, BSD, Zlib, alone or as alternatives. jemalloc,
the C library of `tikv-jemalloc-sys`, is BSD-2-Clause. The standard
library of Rust is `Apache-2.0 OR MIT`, musl is MIT. None asks for the
source of a static link. The binary also links the runtime of GCC
(`libgcc.a`, `libgcc_eh.a`, `crtbeginS.o`, `crtendS.o`): the GCC Runtime
Library Exception 3.1 allows their static link with no condition on the
source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
