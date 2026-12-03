# static-pkgs

The static tools that the projects of PodUtils pin by SHA-256. Each
package has a recipe in `pkgs/NAME/`. A workflow builds it in a container
that is pinned by digest, checks that each binary is static, and
publishes a GitHub release with the binaries, the exact source of each
part, the SHA-256 of each file and its signature, and an image on
ghcr.io.

## Packages

`catalog/tools.toml` tracks each tool: published, test build, recipe,
wanted or blocked, with its package, its source and its last release.
`scripts/catalog.py render` writes this table, and `scripts/catalog.py
check` (in `lint.yml`) fails when the table, `pkgs/` or the releases
drift from the catalog. Each package builds for `linux-amd64` and
`linux-arm64` unless its `pkg.toml` says otherwise.

<!-- catalog:start -->
| Tool | State | Package | Release | Strategy | Asked by |
| --- | --- | --- | --- | --- | --- |
| actionlint | published | [actionlint](pkgs/actionlint/README.md) | [`actionlint-1.7.12`](https://github.com/PodUtils/static-pkgs/releases/tag/actionlint-1.7.12) | mirror | all projects (survey T-015) |
| age | published | [age](pkgs/age/README.md) | [`age-1.4.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/age-1.4.0.1) | source | issue #1 |
| bash | published | [bash](pkgs/bash/README.md) | [`bash-5.3.20`](https://github.com/PodUtils/static-pkgs/releases/tag/bash-5.3.20) | source | owner |
| bsdtar | published | [libarchive](pkgs/libarchive/README.md) | [`libarchive-3.8.11`](https://github.com/PodUtils/static-pkgs/releases/tag/libarchive-3.8.11) | source | owner |
| busybox | published | [busybox](pkgs/busybox/README.md) | [`busybox-1.38.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/busybox-1.38.0.1) | source | issue #1 |
| bwrap | published | [bubblewrap](pkgs/bubblewrap/README.md) | [`bubblewrap-0.13.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/bubblewrap-0.13.1.1) | source | issue #1, owner |
| cargo-deny | published | [cargo-deny](pkgs/cargo-deny/README.md) | [`cargo-deny-0.22.2`](https://github.com/PodUtils/static-pkgs/releases/tag/cargo-deny-0.22.2) | mirror | the Rust projects (survey T-015) |
| cloud-hypervisor | published | [cloud-hypervisor](pkgs/cloud-hypervisor/README.md) | [`cloud-hypervisor-55.0`](https://github.com/PodUtils/static-pkgs/releases/tag/cloud-hypervisor-55.0) | mirror | survey T-015 |
| coredns | published | [coredns](pkgs/coredns/README.md) | [`coredns-1.15.0`](https://github.com/PodUtils/static-pkgs/releases/tag/coredns-1.15.0) | mirror | podcrates, podssh (survey T-015) |
| cosign | published | [cosign](pkgs/cosign/README.md) | [`cosign-3.1.6`](https://github.com/PodUtils/static-pkgs/releases/tag/cosign-3.1.6) | mirror | podnet, podcrates, podssh, podrunner, podinit, pods (survey T-015) |
| curl | published | [curl](pkgs/curl/README.md) | [`curl-8.23.0`](https://github.com/PodUtils/static-pkgs/releases/tag/curl-8.23.0) | source | podvm, podssh, podnet, podcrates, podrunner (survey T-015), owner |
| diffutils | published | [diffutils](pkgs/diffutils/README.md) | [`diffutils-3.12`](https://github.com/PodUtils/static-pkgs/releases/tag/diffutils-3.12) | source | owner |
| dropbear | published | [dropbear](pkgs/dropbear/README.md) | [`dropbear-2026.94`](https://github.com/PodUtils/static-pkgs/releases/tag/dropbear-2026.94) | source | podssh (survey T-015), owner |
| e2fsprogs | published | [e2fsprogs](pkgs/e2fsprogs/README.md) | [`e2fsprogs-1.47.4`](https://github.com/PodUtils/static-pkgs/releases/tag/e2fsprogs-1.47.4) | source | survey T-015, owner |
| earlyoom | published | [earlyoom](pkgs/earlyoom/README.md) | [`earlyoom-1.9.0`](https://github.com/PodUtils/static-pkgs/releases/tag/earlyoom-1.9.0) | source | survey T-015 |
| erofs-utils | published | [erofs-utils](pkgs/erofs-utils/README.md) | [`erofs-utils-1.9.4.1`](https://github.com/PodUtils/static-pkgs/releases/tag/erofs-utils-1.9.4.1) | source | podcrates (COORD-163) |
| fd | published | [fd](pkgs/fd/README.md) | [`fd-10.5.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/fd-10.5.2.1) | source | issue #1 |
| findutils | published | [findutils](pkgs/findutils/README.md) | [`findutils-4.11.0`](https://github.com/PodUtils/static-pkgs/releases/tag/findutils-4.11.0) | source | owner |
| git | published | [git](pkgs/git/README.md) | [`git-2.56.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/git-2.56.1.1) | source | issue #1 |
| grep | published | [grep](pkgs/grep/README.md) | [`grep-3.12`](https://github.com/PodUtils/static-pkgs/releases/tag/grep-3.12) | source | owner |
| gzip | published | [gzip](pkgs/gzip/README.md) | [`gzip-1.15`](https://github.com/PodUtils/static-pkgs/releases/tag/gzip-1.15) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| incus | published | [incus](pkgs/incus/README.md) | [`incus-7.7.0`](https://github.com/PodUtils/static-pkgs/releases/tag/incus-7.7.0) | mirror | owner |
| iproute2 | published | [iproute2](pkgs/iproute2/README.md) | [`iproute2-7.3.0`](https://github.com/PodUtils/static-pkgs/releases/tag/iproute2-7.3.0) | source | podnet, podinit (survey T-015), owner |
| jq | published | [jq](pkgs/jq/README.md) | [`jq-1.8.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/jq-1.8.2.1) | source | issue #1 |
| kmod | published | [kmod](pkgs/kmod/README.md) | [`kmod-34.4`](https://github.com/PodUtils/static-pkgs/releases/tag/kmod-34.4) | source | owner |
| less | published | [less](pkgs/less/README.md) | [`less-710`](https://github.com/PodUtils/static-pkgs/releases/tag/less-710) | source | owner |
| nftables | published | [nftables](pkgs/nftables/README.md) | [`nftables-1.1.7`](https://github.com/PodUtils/static-pkgs/releases/tag/nftables-1.1.7) | source | podnet, podinit (survey T-015) |
| node | published | [node](pkgs/node/README.md) | [`node-26.14.0`](https://github.com/PodUtils/static-pkgs/releases/tag/node-26.14.0) | source | podvm (COORD-277) |
| openssh | published | [openssh](pkgs/openssh/README.md) | [`openssh-10.6.2`](https://github.com/PodUtils/static-pkgs/releases/tag/openssh-10.6.2) | source | podssh, podvm, podcrates, podinit, podrunner (survey T-015), owner |
| openssl | published | [openssl](pkgs/openssl/README.md) | [`openssl-4.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/openssl-4.1.1) | source | podssh, podcrates, podrunner, podvm (survey T-015), owner |
| passt | published | [passt](pkgs/passt/README.md) | [`passt-2026.10.02`](https://github.com/PodUtils/static-pkgs/releases/tag/passt-2026.10.02) | source | survey T-015 |
| patchelf | published | [patchelf](pkgs/patchelf/README.md) | [`patchelf-0.19.3`](https://github.com/PodUtils/static-pkgs/releases/tag/patchelf-0.19.3) | source | owner |
| pkgconf | published | [pkgconf](pkgs/pkgconf/README.md) | [`pkgconf-3.0.11`](https://github.com/PodUtils/static-pkgs/releases/tag/pkgconf-3.0.11) | source | owner |
| qemu | published | [qemu](pkgs/qemu/README.md) | [`qemu-11.1.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/qemu-11.1.3.1) | source | podvm (COORD-277) |
| rclone | published | [rclone](pkgs/rclone/README.md) | [`rclone-1.76.0`](https://github.com/PodUtils/static-pkgs/releases/tag/rclone-1.76.0) | mirror | owner |
| ripgrep | published | [ripgrep](pkgs/ripgrep/README.md) | [`ripgrep-16.0.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/ripgrep-16.0.0.1) | source | issue #1 |
| rsync | published | [rsync](pkgs/rsync/README.md) | [`rsync-3.5.2`](https://github.com/PodUtils/static-pkgs/releases/tag/rsync-3.5.2) | source | owner |
| sed | published | [sed](pkgs/sed/README.md) | [`sed-4.10`](https://github.com/PodUtils/static-pkgs/releases/tag/sed-4.10) | source | owner |
| skopeo | published | [skopeo](pkgs/skopeo/README.md) | [`skopeo-1.25.2`](https://github.com/PodUtils/static-pkgs/releases/tag/skopeo-1.25.2) | source | podrunner, podos (survey T-015) |
| socat | published | [socat](pkgs/socat/README.md) | [`socat-1.8.1.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/socat-1.8.1.3.1) | source | issue #1 |
| strace | published | [strace](pkgs/strace/README.md) | [`strace-7.3`](https://github.com/PodUtils/static-pkgs/releases/tag/strace-7.3) | source | owner |
| tailcat | published | [tailcat](pkgs/tailcat/README.md) | [`tailcat-0.8.0`](https://github.com/PodUtils/static-pkgs/releases/tag/tailcat-0.8.0) | mirror | owner |
| tailscale | published | [tailscale](pkgs/tailscale/README.md) | [`tailscale-1.106.3`](https://github.com/PodUtils/static-pkgs/releases/tag/tailscale-1.106.3) | mirror | owner |
| tar | published | [tar](pkgs/tar/README.md) | [`tar-1.35`](https://github.com/PodUtils/static-pkgs/releases/tag/tar-1.35) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| tmux | published | [tmux](pkgs/tmux/README.md) | [`tmux-3.8.1`](https://github.com/PodUtils/static-pkgs/releases/tag/tmux-3.8.1) | source | issue #1 |
| tree | published | [tree](pkgs/tree/README.md) | [`tree-2.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/tree-2.2.1) | source | owner |
| unbound | published | [unbound](pkgs/unbound/README.md) | [`unbound-1.26.2`](https://github.com/PodUtils/static-pkgs/releases/tag/unbound-1.26.2) | source | podcrates, podssh (survey T-015) |
| util-linux | published | [util-linux](pkgs/util-linux/README.md) | [`util-linux-2.42.4`](https://github.com/PodUtils/static-pkgs/releases/tag/util-linux-2.42.4) | source | owner |
| websocat | published | [websocat](pkgs/websocat/README.md) | [`websocat-1.14.2`](https://github.com/PodUtils/static-pkgs/releases/tag/websocat-1.14.2) | mirror | survey T-015 |
| wget | published | [wget](pkgs/wget/README.md) | [`wget-1.25.0`](https://github.com/PodUtils/static-pkgs/releases/tag/wget-1.25.0) | source | owner |
| wireguard-tools | published | [wireguard-tools](pkgs/wireguard-tools/README.md) | [`wireguard-tools-1.0.20260223`](https://github.com/PodUtils/static-pkgs/releases/tag/wireguard-tools-1.0.20260223) | source | podnet, podinit (survey T-015), owner |
| xz | published | [xz](pkgs/xz/README.md) | [`xz-5.8.4`](https://github.com/PodUtils/static-pkgs/releases/tag/xz-5.8.4) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| zip | published | [gzip](pkgs/gzip/README.md) | [`gzip-1.15`](https://github.com/PodUtils/static-pkgs/releases/tag/gzip-1.15) | source | owner |
| zstd | published | [zstd](pkgs/zstd/README.md) | [`zstd-1.6.0`](https://github.com/PodUtils/static-pkgs/releases/tag/zstd-1.6.0) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| qemu-system-x86_64 with TCG PCID | test-build | [qemu-pcid](pkgs/qemu-pcid/README.md) | - | source | podvm (COORD-281) |
| qemu-user with a translation cache | test-build | [qemu-pcache](pkgs/qemu-pcache/README.md) | - | source | podvm (COORD-282) |
| 7z | recipe | [7zip](pkgs/7zip/README.md) | - | source | owner |
| binutils | recipe | [binutils](pkgs/binutils/README.md) | - | source | owner |
| byacc | recipe | [byacc](pkgs/byacc/README.md) | - | source | owner |
| cargo-zigbuild | recipe | [cargo-zigbuild](pkgs/cargo-zigbuild/README.md) | - | mirror | podcrates, podssh, podnet, podvm, podos (survey T-015) |
| chroot | recipe | [coreutils](pkgs/coreutils/README.md) | - | source | owner |
| colorized logs | recipe | [colorized-logs](pkgs/colorized-logs/README.md) | - | source | owner |
| coreutils | recipe | [coreutils](pkgs/coreutils/README.md) | - | source | owner |
| cron | recipe | [cronie](pkgs/cronie/README.md) | - | source | owner |
| cryptsetup | recipe | [cryptsetup](pkgs/cryptsetup/README.md) | - | source | owner |
| dash | recipe | [dash](pkgs/dash/README.md) | - | source | owner |
| dateutils | recipe | [dateutils](pkgs/dateutils/README.md) | - | source | owner |
| dbus | recipe | [dbus](pkgs/dbus/README.md) | - | source | owner |
| doas | recipe | [doas](pkgs/doas/README.md) | - | source | owner |
| docker static bundle | recipe | [docker](pkgs/docker/README.md) | - | mirror | podrunner (survey T-015) |
| dos2unix | recipe | [dos2unix](pkgs/dos2unix/README.md) | - | source | owner |
| dwarfs | recipe | [dwarfs](pkgs/dwarfs/README.md) | - | mirror | owner |
| execline | recipe | [execline](pkgs/execline/README.md) | - | source | owner |
| exfatprogs | recipe | [exfatprogs](pkgs/exfatprogs/README.md) | - | source | owner |
| fuse | recipe | [fuse](pkgs/fuse/README.md) | - | source | owner |
| fuse-exfat | recipe | [fuse-exfat](pkgs/fuse-exfat/README.md) | - | source | owner |
| fuse-overlayfs | recipe | [fuse-overlayfs](pkgs/fuse-overlayfs/README.md) | - | source | owner |
| fuse3 | recipe | [fuse3](pkgs/fuse3/README.md) | - | source | owner |
| gawk | recipe | [gawk](pkgs/gawk/README.md) | - | source | owner |
| gdb | recipe | [gdb](pkgs/gdb/README.md) | - | source | owner |
| gettext | recipe | [gettext](pkgs/gettext/README.md) | - | source | owner |
| inotify-tools | recipe | [inotify-tools](pkgs/inotify-tools/README.md) | - | source | owner |
| iperf3 | recipe | [iperf3](pkgs/iperf3/README.md) | - | source | owner |
| iputils | recipe | [iputils](pkgs/iputils/README.md) | - | source | owner |
| libcap | recipe | [libcap](pkgs/libcap/README.md) | - | source | owner |
| libcap-ng | recipe | [libcap-ng](pkgs/libcap-ng/README.md) | - | source | owner |
| moreutils | recipe | [moreutils](pkgs/moreutils/README.md) | - | source | owner |
| mtools | recipe | [mtools](pkgs/mtools/README.md) | - | source | survey T-015 |
| nano | recipe | [nano](pkgs/nano/README.md) | - | source | owner |
| net-tools | recipe | [net-tools](pkgs/net-tools/README.md) | - | source | owner |
| netcat | recipe | [netcat](pkgs/netcat/README.md) | - | source | owner |
| openvpn | recipe | [openvpn](pkgs/openvpn/README.md) | - | source | owner |
| procps | recipe | [procps-ng](pkgs/procps-ng/README.md) | - | source | owner |
| proot | recipe | [proot](pkgs/proot/README.md) | - | source | owner |
| psmisc | recipe | [psmisc](pkgs/psmisc/README.md) | - | source | owner |
| python3 | recipe | [python3](pkgs/python3/README.md) | - | source | survey T-015 |
| rlwrap | recipe | [rlwrap](pkgs/rlwrap/README.md) | - | source | owner |
| shadow | recipe | [shadow](pkgs/shadow/README.md) | - | source | owner |
| shellcheck | recipe | [shellcheck](pkgs/shellcheck/README.md) | - | mirror | all projects (survey T-015) |
| slirp4netns | recipe | [slirp4netns](pkgs/slirp4netns/README.md) | - | source | owner |
| sqlite | recipe | [sqlite](pkgs/sqlite/README.md) | - | source | owner |
| squashfs-tools | recipe | [squashfs-tools](pkgs/squashfs-tools/README.md) | - | source | survey T-015, owner |
| squashfs-tools-ng | recipe | [squashfs-tools-ng](pkgs/squashfs-tools-ng/README.md) | - | source | owner |
| sshpass | recipe | [sshpass](pkgs/sshpass/README.md) | - | source | owner |
| sudo | recipe | [sudo](pkgs/sudo/README.md) | - | source | owner |
| swtpm | recipe | [swtpm](pkgs/swtpm/README.md) | - | source | podcrates, podssh (survey T-015) |
| vim | recipe | [vim](pkgs/vim/README.md) | - | source | owner |
| virtiofsd | recipe | [virtiofsd](pkgs/virtiofsd/README.md) | - | source | survey T-015 |
| vnstat | recipe | [vnstat](pkgs/vnstat/README.md) | - | source | owner |
| which | recipe | [which](pkgs/which/README.md) | - | source | owner |
| xclip | recipe | [xclip](pkgs/xclip/README.md) | - | source | owner |
| xdotool | recipe | [xdotool](pkgs/xdotool/README.md) | - | source | owner |
| xorriso | recipe | [xorriso](pkgs/xorriso/README.md) | - | source | survey T-015 |
| zig | recipe | [zig](pkgs/zig/README.md) | - | mirror | podcrates, podssh, podnet, podvm, podos (survey T-015) |
| firecracker | blocked | - | - | mirror | survey T-015 |
<!-- catalog:end -->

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

* `release-index.json`: the release index (`release-index.v1` of
  podcrates): each file with its SHA-256 and size, the commit, and the
  identity of the signer. `scripts/assemble.sh` writes it with
  `release-index.py` of podcrates (pinned by SHA-256) before
  `SHA256SUMS`, so the signature of `SHA256SUMS` signs it too. The run on
  `main` checks it with `pod-release sums --all`; the run on the tag with
  `pod-release verify`. Releases before 2026-12-03 have no index.
  Verify a download with `pod-release` of podcrates:

  ```sh
  pod-release verify --repo PodUtils/static-pkgs --tag TAG DIR
  ```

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
scripts/mirror.sh      the build of a mirror package ([mirror] of pkg.toml)
scripts/mirror-check.sh  the check of a mirror package
scripts/catalog.py     checks catalog/tools.toml, writes the table above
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
