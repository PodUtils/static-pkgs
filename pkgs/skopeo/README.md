# skopeo

skopeo 1.25.2, the tool of container images and registries, fully static
(Go with `CGO_ENABLED=0`), for a Linux host (each of `hosts` in `pkg.toml`). Upstream
publishes no Linux binary.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`1.25.2`, or
`1.25.2.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `skopeo-RELEASE-linux-ARCH.tar.gz` | `./bin/skopeo` |
| `skopeo-RELEASE-linux-ARCH.linked.txt` | each Go module of the link (`go version -m`), its owner and its source asset |
| `skopeo-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source, one copy for all hosts: `skopeo-1.25.2.tar.xz`, the git
archive of the commit of the tag `v1.25.2`, with `vendor/`.

## Use

skopeo reads the policy `/etc/containers/policy.json` and the registry
configuration `/etc/containers/registries.conf` of the host; with no
policy, give `--insecure-policy` or `--policy FILE`.

## Features

On: each transport of containers/image (`docker://`, `oci:`,
`oci-archive:`, `dir:`, `docker-archive:`, `docker-daemon:`,
`containers-storage:` with the overlay and vfs drivers), `copy`, `sync`,
`inspect`, `delete`, `list-tags`, `login`, the signatures of sigstore and
of OpenPGP (the OpenPGP of Go: tag `containers_image_openpgp`). Off: GPGME
(cgo), the storage drivers btrfs and devicemapper (cgo).

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`) and
uses the functions of `scripts/pkglib.sh`. It fetches the tag `v1.25.2`
of github.com/containers/skopeo, checks that it is the commit of
`pkg.toml`, and writes its git archive as the source asset. It runs `go
build` of `./cmd/skopeo` with the Go of Alpine, `-mod=vendor`,
`CGO_ENABLED=0`, `-trimpath` and the tags above. It checks that `skopeo`
is static and its version, and writes `linked.txt` from `go version -m`:
each module must be in `vendor/modules.txt`.

`check.sh` runs after the build: the member of the archive,
`check-static.sh` of podcrates, `--version`, a copy of an OCI image of a
test to a directory and back and `inspect --raw`, `skopeo --version` in a
`scratch` container, and `scripts/pkg.py linked`.

## Licence

skopeo is Apache-2.0. The vendored Go modules are Apache-2.0, BSD, MIT,
MPL-2.0 and ISC (`vendor/*/LICENSE` of the source asset); the Go
standard library is BSD-3-Clause.

The recipe is of this repository (0BSD). `scripts/pkglib.sh` and
`scripts/pkgchecklib.sh` are the common functions of the recipes of
T-016.
