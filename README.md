# static-pkgs

The static tools that the projects of PodUtils pin by SHA-256. Each
package has a recipe in `pkgs/NAME/`. A workflow builds it in a container
that is pinned by digest, checks that each binary is static, and
publishes a GitHub release with the binaries, the exact source of each
part, the SHA-256 of each file and its signature, and an image on
ghcr.io.

## Packages

Each package builds for `linux-amd64` and `linux-arm64`. The column
Release gives the last published release.

| Package | Release | Contents | Licence (recipe) |
| --- | --- | --- | --- |
| [age](pkgs/age/README.md) | `age-1.4.0` | `bin/age`, `bin/age-keygen` | BSD-3-Clause (0BSD) |
| [bubblewrap](pkgs/bubblewrap/README.md) | `bubblewrap-0.13.1` | `bin/bwrap` | LGPL-2.0-or-later (0BSD) |
| [busybox](pkgs/busybox/README.md) | `busybox-1.38.0` | `bin/busybox` | GPL-2.0-only (0BSD) |
| [erofs-utils](pkgs/erofs-utils/README.md) | `erofs-utils-1.9.4` | `bin/mkfs.erofs`, `bin/fsck.erofs`, `bin/dump.erofs` (lz4, zstd) | GPL-2.0-or-later (0BSD) |
| [fd](pkgs/fd/README.md) | `fd-10.5.2` | `bin/fd` | MIT OR Apache-2.0 (0BSD) |
| [git](pkgs/git/README.md) | `git-2.56.1` | `bin/git`, `libexec/git-core` (with `git-remote-https`, Mbed TLS) | GPL-2.0-only (0BSD) |
| [jq](pkgs/jq/README.md) | `jq-1.8.2` | `bin/jq` | MIT (0BSD) |
| [node](pkgs/node/README.md) | `node-26.14.0` | `bin/node` (V8 14.6: JSPI, memory64, SIMD) | MIT (0BSD) |
| [qemu](pkgs/qemu/README.md) | `qemu-11.1.3.1` | `qemu-system-GUEST` (6 guests), `qemu-TARGET` (9 user-mode targets), `qemu-img`, `share/qemu` | GPL-2.0-only (MIT) |
| [ripgrep](pkgs/ripgrep/README.md) | `ripgrep-16.0.0` | `bin/rg` | Unlicense OR MIT (0BSD) |
| [socat](pkgs/socat/README.md) | `socat-1.8.1.3` | `bin/socat` | GPL-2.0-only (0BSD) |
| [tmux](pkgs/tmux/README.md) | `tmux-3.8` | `bin/tmux` | ISC (0BSD) |

## Releases

A release is the tag `NAME-VERSION`, or `NAME-VERSION.N` (N >= 1) for a
rebuild of the same version. A release never changes. Its files:

* `PART-RELEASE-linux-ARCH.tar.gz`: one archive for each part and host,
  with the installed layout (`./bin/NAME`, `./share/...`).
* `NAME-UNAME_M-Linux-SET`: each `./bin/NAME` of each archive as a bare
  binary (`UNAME_M` as `uname -m`: `x86_64`, `aarch64`; `SET` the feature
  set, `full` by default), for example `tmux-aarch64-Linux-full`. A
  consumer downloads it with no archive tool. From the releases after
  2026-12-03.
* `NAME-RELEASE-linux-ARCH.components.txt`: each package of the build
  container, with its version and its licence.
* `NAME-RELEASE-linux-ARCH.linked.txt`: each input file of the static
  link, with its owner, its licence and its source asset.
* The source of each part (`*.tar.*`, `*.sig`): the release lists them
  (`scripts/pkg.py sources`), and the workflow fails when a file of the
  link with a copyleft licence has no source asset.
* `SHA256SUMS`: the SHA-256 of each file above.
* `SHA256SUMS.sigstore.json`: the keyless cosign signature (a Sigstore
  bundle) of `SHA256SUMS` by `release.yml` of this repository at the tag.
  The first three releases (`qemu-11.1.3`, `qemu-11.1.3.1`,
  `node-26.14.0`) have `NAME-RELEASE.attestation.jsonl` (build
  provenance) in its place.

Each release after 2026-12-02 also has the image
`ghcr.io/podutils/static-pkgs:NAME-RELEASE`: one `FROM scratch` image for
each host with the files of its archives at `/` (`PATH=/bin`). The body of
the release gives the digest of the index and of each platform.

`release-index.json` (`pod-release` of podcrates) waits for podcrates to
accept the tags `NAME-VERSION` (COORD-002, issue #3).

### Make a release

1. Run `release.yml` with `dry_run: true` on `main`. Each host builds and
   checks, and the image job compares the image with the archives. The
   package `all` starts a dry run of each package of `pkgs/`.
2. Run it with `dry_run: false` on `main` (the owner, or a session on a
   ruling of the owner). The run builds again, then pushes the tag
   `NAME-RELEASE` and starts `release.yml` on the tag with the id of the
   run. The run on the tag signs `SHA256SUMS`, makes the release, and
   pushes the image.

## Pin an asset

A consumer pins the URL and the SHA-256 of each asset, and checks the
SHA-256 before it uses a byte:

```sh
url=https://github.com/PodUtils/static-pkgs/releases/download/qemu-11.1.3/qemu-img-11.1.3-linux-amd64.tar.gz
sum=SHA256_FROM_SHA256SUMS
curl -qfsSL -o qemu-img.tar.gz "$url"
echo "$sum  qemu-img.tar.gz" | sha256sum -c -
tar -xzf qemu-img.tar.gz ./bin/qemu-img
```

Read the SHA-256 from `SHA256SUMS` of the release once, check its
signature once, and write the value into the pin of the consumer. For a
release with `SHA256SUMS.sigstore.json` (TAG is the release):

```sh
gh release download TAG -R PodUtils/static-pkgs -p SHA256SUMS -p SHA256SUMS.sigstore.json -p 'NAME-*'
cosign verify-blob --bundle SHA256SUMS.sigstore.json \
  --certificate-identity https://github.com/PodUtils/static-pkgs/.github/workflows/release.yml@refs/tags/TAG \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com SHA256SUMS
sha256sum -c --ignore-missing SHA256SUMS
```

For a release with `NAME-RELEASE.attestation.jsonl`, check the
provenance of a file in place of the signature:
`gh attestation verify FILE -R PodUtils/static-pkgs`.

## Layout

```text
pkgs/NAME/pkg.toml     the pins: upstream (repo, ref, commit, tarball,
                       SHA-256, signer), the parts, the image by digest,
                       the hosts, the licences
pkgs/NAME/build.sh     the build in the container (build.script)
pkgs/NAME/check.sh     the checks of the assets on the host (build.check)
pkgs/NAME/README.md    the notes of the package
pkgs/NAME/keys/        the public keys of the signers of upstream
scripts/pkg.py         reads and checks each pkg.toml
scripts/build.sh       runs build.script in the pinned container
scripts/assemble.sh    the assets of each host, SHA256SUMS, the notes
scripts/image.sh       the FROM scratch image of a release, and its check
.github/workflows/     release.yml (build and publish), lint.yml
```

The container gets `pkgs/NAME/` read-only at `/recipe`, an empty `/out`,
and the values of `python3 -I scripts/pkg.py env pkgs/NAME RELEASE ARCH`.
It writes the assets of its host to `/out/dist` and the source to
`/out/source`.

## Build and publish

Build and check, publish nothing (a dry run):

```sh
gh workflow run release.yml -R PodUtils/static-pkgs -f package=qemu -f release=11.1.3 -f dry_run=true
```

Publish the release `qemu-11.1.3` (from `main` only):

```sh
gh workflow run release.yml -R PodUtils/static-pkgs -f package=qemu -f release=11.1.3 -f dry_run=false
```

Build locally (Docker on a host of the package):

```sh
sh scripts/build.sh qemu 11.1.3 amd64 out/qemu-amd64
CHECK_STATIC=PATH/TO/podcrates/scripts/check-static.sh \
  sh pkgs/qemu/check.sh out/qemu-amd64/dist 11.1.3 amd64
```

## Documents

* [AGENTS.md](AGENTS.md)
* [docs/HANDOFF.md](docs/HANDOFF.md)
* [docs/decisions.md](docs/decisions.md)
* [docs/hosted-sessions.md](docs/hosted-sessions.md)
* [docs/maintenance.md](docs/maintenance.md)
* [TODO/PROGRESS.md](TODO/PROGRESS.md)
* [TODO/ROADMAP.md](TODO/ROADMAP.md)
* [SECURITY.md](SECURITY.md)

## Licence

The files of this repository are 0BSD (`LICENSE`). Each package keeps its
own licence, and a recipe from another project keeps its notice
(`pkgs/NAME/README.md`).
