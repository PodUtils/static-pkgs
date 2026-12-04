# age

age 1.4.0 (`age` and `age-keygen`), the file encryption tool, fully
static for a Linux host (each of `hosts` in `pkg.toml`). The Go toolchain builds it with
`CGO_ENABLED=0`: the linker of Go writes a static ELF with no libc.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.4.0`, or
`1.4.0.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `age-RELEASE-linux-ARCH.tar.gz` | `./bin/age`, `./bin/age-keygen` |
| `age-RELEASE-linux-ARCH.linked.txt` | each Go module of the link, its owner, its licence and its source asset |
| `age-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `age-v1.4.0-source.tar.gz` | the source tarball of upstream: `git archive` of the commit, `vendor/` (`go mod vendor`) and the files `version.go` |
| `age-v1.4.0-source.tar.gz.proof` | the Sigsum proof of the tarball (`SIGSUM.md` of the source) |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `go`. The Alpine packages are not
   pinned: `components.txt` records them.
2. It downloads the tarball and its proof, and checks the SHA-256 of the
   tarball. It installs `sigsum-verify` of `sigsum-go` v0.13.1 (the
   version of `SIGSUM.md`; `go install` checks the module with the
   checksum database of Go). It checks the proof with the keys of
   upstream (`keys/age-sigsum-key.pub`) and the policy
   `sigsum-generic-2025-1`.
3. It fetches the tag `v1.4.0`, checks that it is the commit
   `27282b6f4feedd127d810e21e119d1ca61fcbadb`, and checks that each file
   of the commit has the same bytes in the tarball. The tarball adds only
   `vendor/` and `cmd/*/version.go`, `extra/*/version.go`.
4. It runs `go mod vendor` again and checks that `vendor/` of the tarball
   is the same: each module has the hash of `go.sum`.
5. It runs `go build -mod=vendor -trimpath` for `./cmd/age` and
   `./cmd/age-keygen` with `CGO_ENABLED=0` and `GOTOOLCHAIN=local`. It
   checks that each binary is static and reports `v1.4.0`, and writes the
   archive.
6. The linker of Go writes no map. `go version -m` of each binary gives
   each module of the link, and `linked.txt` records it: the owner `age`
   (the module of age and its vendored modules, with the source asset
   `age-v1.4.0-source.tar.gz`; the licence comes from `LICENSE` of the
   module), and `apk:go` (the standard library and the runtime of Go).

`check.sh` runs on the runner after the build: the members of the
archive, `check-static.sh` of podcrates, `--version` of each binary, a
round trip (`age-keygen`, `age -r`, `age -d`, `age -a`), `--version` of
each binary in a `scratch` container with no network, and
`scripts/pkg.py linked` on `linked.txt`. With no `docker`, the test in a
`scratch` container does not run, and `check.sh` writes a message.

## Licence

age is BSD-3-Clause. The Go modules of the link
(`filippo.io/edwards25519`, `filippo.io/hpke`, `filippo.io/nistec`,
`golang.org/x/crypto`, `golang.org/x/sys`, `golang.org/x/term`) and the
standard library of Go are BSD-3-Clause; none asks for the source of a
static link. The source tarball is an asset all the same.

The recipe is of this repository (0BSD).
