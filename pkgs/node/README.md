# node

Node.js 26.14.0 (LTS), fully static with musl (`--fully-static`), for a
Linux host (amd64, arm64). It runs the `unkernel` rung of podvm: Linux on
wasm64, which needs JSPI, memory64 and SIMD of WebAssembly. V8 14.6 has
each of them with no flag; Node.js 24 (V8 13.6) needs
`--experimental-wasm-jspi`.

## Assets

For each host ARCH (`amd64`, `arm64`) and release RELEASE (`26.14.0`, or
`26.14.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `node-RELEASE-linux-ARCH.tar.gz` | `./bin/node` |
| `node-RELEASE-linux-ARCH.features.txt` | the V8 version, and `yes` for each feature of WebAssembly that runs with no flag: `simd`, `memory64`, `jspi` (`features.mjs`) |
| `node-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `node-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `node-v26.14.0.tar.xz` | the release tarball of upstream, with the source of each dependency in `deps/` |
| `SHASUMS256.txt`, `SHASUMS256.txt.sig` | the SHA-256 of the files of the release of upstream, and its signature by a release key of Node.js |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `python3`, `g++`, `make` and
   `linux-headers`. The Alpine packages are not pinned:
   `components.txt` records them.
2. It downloads the tarball, `SHASUMS256.txt` and its signature. It
   checks the signature by `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356`
   (`keys/`; a releaser in `README.md` of the source), the SHA-256 of the
   tarball in `SHASUMS256.txt`, and the SHA-256 of `pkg.toml`.
3. It fetches the tag `v26.14.0`, checks that it is the commit
   `193c052e408b17c35a6c867858c16bcdfe89f5da`, and checks that each file
   of the commit that is in the tarball has the same bytes. The tarball
   leaves out some files of the commit.
4. It runs `./configure --fully-static` and `make`. Node.js builds its
   dependencies (V8, libuv, OpenSSL, ICU and the others) from `deps/` of
   the tarball.
5. It strips `node`, checks that it is static and that it reports
   `v26.14.0`, and writes the archive.
6. It runs `features.mjs` and writes `features.txt`.
7. It reads the map that GNU ld writes for the link of `node`
   (`scripts/link-inputs.py`), and writes `linked.txt`.

`check.sh` runs on the runner after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, `features.mjs` again (each
feature passes, and the output is `features.txt`), a hash of `node:crypto`
and a format of `Intl`, and `scripts/pkg.py linked` on `linked.txt`.

## Licence

Node.js is MIT. The dependencies in `deps/` have their licences in
`LICENSE` of the source (V8 BSD-3-Clause, OpenSSL Apache-2.0, ICU
Unicode-3.0, libuv MIT and others); none asks for the source of a static
link. The tarball is an asset all the same. The binary also links musl
(MIT) and the runtime of GCC (`libstdc++.a`, `libgcc.a`, `libgcc_eh.a`):
the GCC Runtime Library Exception 3.1 allows their static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
