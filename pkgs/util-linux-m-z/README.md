# util-linux-m-z

The build of `pkgs/util-linux` (util-linux 2.42.4, fully static with
musl, for nine hosts), with the bare assets of the programs `m` to `z`.
A release of GitHub holds at most 1000 assets, and the 117 programs of
util-linux for nine hosts are 1053 bare assets. The release
`util-linux` of the same version has the bare assets of the programs
`a` to `l`. Each release has the full archive of each host.

## Assets

For each host ARCH and release RELEASE (`2.42.4`, or `2.42.4.N` for a
rebuild):

| Asset | Member or contents |
| --- | --- |
| `util-linux-m-z-RELEASE-linux-ARCH.tar.gz` | `./bin/PROGRAM` for each program of util-linux |
| `PROGRAM-UNAME_M-Linux-full` | each program `m` to `z` (`mount`, `nsenter`, `unshare`, `setpriv`, ...), the bytes of `./bin/PROGRAM` |
| `util-linux-m-z-RELEASE-linux-ARCH.linked.txt` | each input file of the static links, its owner, its licence and its source asset |
| `util-linux-m-z-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build |

The source: the same source assets as `util-linux`.

## Build

`pkg.toml` has `variant-of = "util-linux"`: `scripts/pkg.py check`
fails when a pin (the version, the hosts, the source, the image, each
dep, each exception) is not the pin of `pkgs/util-linux`. `build.sh`
runs the `build.sh` of `pkgs/util-linux` (the archive gets the name of
this package). `check.sh` runs the `check.sh` of `pkgs/util-linux` for
this package (`CK_PKGDIR`). `bare = ["[m-z]*"]` gives the bare assets
(`scripts/assemble.sh`). See `pkgs/util-linux/README.md` for the
features, the build and the use.

## Licence

As `pkgs/util-linux`: util-linux is GPL-2.0-or-later, with parts under
other licences (`licence-note` of `pkg.toml`). The source of each part is
an asset. The recipe is of this repository (0BSD).
