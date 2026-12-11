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
| 7z | published | [7zip](pkgs/7zip/README.md) | [`7zip-26.06.1`](https://github.com/PodUtils/static-pkgs/releases/tag/7zip-26.06.1) | source | owner |
| actionlint | published | [actionlint](pkgs/actionlint/README.md) | [`actionlint-1.7.12.1`](https://github.com/PodUtils/static-pkgs/releases/tag/actionlint-1.7.12.1) | mirror | all projects (survey T-015) |
| age | published | [age](pkgs/age/README.md) | [`age-1.4.0.2`](https://github.com/PodUtils/static-pkgs/releases/tag/age-1.4.0.2) | source | issue #1 |
| apptainer | published | [apptainer](pkgs/apptainer/README.md) | [`apptainer-1.6.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/apptainer-1.6.0.1) | source | owner |
| archivemount | published | [archivemount](pkgs/archivemount/README.md) | [`archivemount-1.3`](https://github.com/PodUtils/static-pkgs/releases/tag/archivemount-1.3) | source | owner (a helper of apptainer, T-030) |
| bash | published | [bash](pkgs/bash/README.md) | [`bash-5.3.20.1`](https://github.com/PodUtils/static-pkgs/releases/tag/bash-5.3.20.1) | source | owner |
| binutils | published | [binutils](pkgs/binutils/README.md) | [`binutils-2.47.2`](https://github.com/PodUtils/static-pkgs/releases/tag/binutils-2.47.2) | source | owner |
| bsdtar | published | [libarchive](pkgs/libarchive/README.md) | [`libarchive-3.8.11.1`](https://github.com/PodUtils/static-pkgs/releases/tag/libarchive-3.8.11.1) | source | owner |
| busybox | published | [busybox](pkgs/busybox/README.md) | [`busybox-1.38.0.2`](https://github.com/PodUtils/static-pkgs/releases/tag/busybox-1.38.0.2) | source | issue #1 |
| bwrap | published | [bubblewrap](pkgs/bubblewrap/README.md) | [`bubblewrap-0.13.1.2`](https://github.com/PodUtils/static-pkgs/releases/tag/bubblewrap-0.13.1.2) | source | issue #1, owner |
| byacc | published | [byacc](pkgs/byacc/README.md) | [`byacc-20260126.1`](https://github.com/PodUtils/static-pkgs/releases/tag/byacc-20260126.1) | source | owner |
| cargo-deny | published | [cargo-deny](pkgs/cargo-deny/README.md) | [`cargo-deny-0.22.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/cargo-deny-0.22.2.1) | mirror | the Rust projects (survey T-015) |
| cargo-zigbuild | published | [cargo-zigbuild](pkgs/cargo-zigbuild/README.md) | [`cargo-zigbuild-0.24.1`](https://github.com/PodUtils/static-pkgs/releases/tag/cargo-zigbuild-0.24.1) | mirror | podcrates, podssh, podnet, podvm, podos (survey T-015) |
| chroot | published | [coreutils](pkgs/coreutils/README.md) | [`coreutils-9.12.2`](https://github.com/PodUtils/static-pkgs/releases/tag/coreutils-9.12.2) | source | owner |
| cloud-hypervisor | published | [cloud-hypervisor](pkgs/cloud-hypervisor/README.md) | [`cloud-hypervisor-55.0`](https://github.com/PodUtils/static-pkgs/releases/tag/cloud-hypervisor-55.0) | mirror | survey T-015 |
| colorized logs | published | [colorized-logs](pkgs/colorized-logs/README.md) | [`colorized-logs-2.7.1`](https://github.com/PodUtils/static-pkgs/releases/tag/colorized-logs-2.7.1) | source | owner |
| coredns | published | [coredns](pkgs/coredns/README.md) | [`coredns-1.15.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/coredns-1.15.0.1) | mirror | podcrates, podssh (survey T-015) |
| coreutils | published | [coreutils](pkgs/coreutils/README.md) | [`coreutils-9.12.2`](https://github.com/PodUtils/static-pkgs/releases/tag/coreutils-9.12.2) | source | owner |
| cosign | published | [cosign](pkgs/cosign/README.md) | [`cosign-3.1.6.1`](https://github.com/PodUtils/static-pkgs/releases/tag/cosign-3.1.6.1) | mirror | podnet, podcrates, podssh, podrunner, podinit, pods (survey T-015) |
| criu | published | [criu](pkgs/criu/README.md) | [`criu-4.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/criu-4.3.1) | source | GitHub #42 (T-043) |
| cron | published | [cronie](pkgs/cronie/README.md) | [`cronie-1.7.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/cronie-1.7.2.1) | source | owner |
| cryptsetup | published | [cryptsetup](pkgs/cryptsetup/README.md) | [`cryptsetup-2.8.9.1`](https://github.com/PodUtils/static-pkgs/releases/tag/cryptsetup-2.8.9.1) | source | owner |
| curl | published | [curl](pkgs/curl/README.md) | [`curl-8.23.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/curl-8.23.0.1) | source | podvm, podssh, podnet, podcrates, podrunner (survey T-015), owner |
| dash | published | [dash](pkgs/dash/README.md) | [`dash-0.5.13.6.1`](https://github.com/PodUtils/static-pkgs/releases/tag/dash-0.5.13.6.1) | source | owner |
| dateutils | published | [dateutils](pkgs/dateutils/README.md) | [`dateutils-0.4.12.1`](https://github.com/PodUtils/static-pkgs/releases/tag/dateutils-0.4.12.1) | source | owner |
| dbus | published | [dbus](pkgs/dbus/README.md) | [`dbus-1.16.4.1`](https://github.com/PodUtils/static-pkgs/releases/tag/dbus-1.16.4.1) | source | owner |
| diffutils | published | [diffutils](pkgs/diffutils/README.md) | [`diffutils-3.12.1`](https://github.com/PodUtils/static-pkgs/releases/tag/diffutils-3.12.1) | source | owner |
| doas | published | [doas](pkgs/doas/README.md) | [`doas-6.8.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/doas-6.8.2.1) | source | owner |
| docker static bundle | published | [docker](pkgs/docker/README.md) | [`docker-29.10.1`](https://github.com/PodUtils/static-pkgs/releases/tag/docker-29.10.1) | mirror | podrunner (survey T-015) |
| dos2unix | published | [dos2unix](pkgs/dos2unix/README.md) | [`dos2unix-7.5.7.1`](https://github.com/PodUtils/static-pkgs/releases/tag/dos2unix-7.5.7.1) | source | owner |
| dropbear | published | [dropbear](pkgs/dropbear/README.md) | [`dropbear-2026.94.1`](https://github.com/PodUtils/static-pkgs/releases/tag/dropbear-2026.94.1) | source | podssh (survey T-015), owner |
| dwarfs | published | [dwarfs](pkgs/dwarfs/README.md) | [`dwarfs-0.15.10.1`](https://github.com/PodUtils/static-pkgs/releases/tag/dwarfs-0.15.10.1) | mirror | owner |
| e2fsprogs | published | [e2fsprogs](pkgs/e2fsprogs/README.md) | [`e2fsprogs-1.47.4.2`](https://github.com/PodUtils/static-pkgs/releases/tag/e2fsprogs-1.47.4.2) | source | survey T-015, owner |
| earlyoom | published | [earlyoom](pkgs/earlyoom/README.md) | [`earlyoom-1.9.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/earlyoom-1.9.0.1) | source | survey T-015 |
| erofs-utils | published | [erofs-utils](pkgs/erofs-utils/README.md) | [`erofs-utils-1.9.4.2`](https://github.com/PodUtils/static-pkgs/releases/tag/erofs-utils-1.9.4.2) | source | podcrates (COORD-163) |
| execline | published | [execline](pkgs/execline/README.md) | [`execline-2.10.0.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/execline-2.10.0.0.1) | source | owner |
| exfatprogs | published | [exfatprogs](pkgs/exfatprogs/README.md) | [`exfatprogs-1.4.5.1`](https://github.com/PodUtils/static-pkgs/releases/tag/exfatprogs-1.4.5.1) | source | owner |
| fd | published | [fd](pkgs/fd/README.md) | [`fd-10.5.2.2`](https://github.com/PodUtils/static-pkgs/releases/tag/fd-10.5.2.2) | source | issue #1 |
| findutils | published | [findutils](pkgs/findutils/README.md) | [`findutils-4.11.0.3`](https://github.com/PodUtils/static-pkgs/releases/tag/findutils-4.11.0.3) | source | owner |
| fuse | published | [fuse](pkgs/fuse/README.md) | [`fuse-2.9.9.1`](https://github.com/PodUtils/static-pkgs/releases/tag/fuse-2.9.9.1) | source | owner |
| fuse-exfat | published | [fuse-exfat](pkgs/fuse-exfat/README.md) | [`fuse-exfat-1.4.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/fuse-exfat-1.4.0.1) | source | owner |
| fuse-overlayfs | published | [fuse-overlayfs](pkgs/fuse-overlayfs/README.md) | [`fuse-overlayfs-1.18.1`](https://github.com/PodUtils/static-pkgs/releases/tag/fuse-overlayfs-1.18.1) | source | owner |
| fuse3 | published | [fuse3](pkgs/fuse3/README.md) | [`fuse3-3.18.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/fuse3-3.18.3.1) | source | owner |
| gawk | published | [gawk](pkgs/gawk/README.md) | [`gawk-5.4.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/gawk-5.4.2.1) | source | owner |
| gdb | published | [gdb](pkgs/gdb/README.md) | [`gdb-18.1.2`](https://github.com/PodUtils/static-pkgs/releases/tag/gdb-18.1.2) | source | owner |
| gettext | published | [gettext](pkgs/gettext/README.md) | [`gettext-1.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/gettext-1.0.1) | source | owner |
| git | published | [git](pkgs/git/README.md) | [`git-2.56.1.3`](https://github.com/PodUtils/static-pkgs/releases/tag/git-2.56.1.3) | source | issue #1 |
| gocryptfs | published | [gocryptfs](pkgs/gocryptfs/README.md) | [`gocryptfs-2.7.0`](https://github.com/PodUtils/static-pkgs/releases/tag/gocryptfs-2.7.0) | source | owner (a helper of apptainer, T-029) |
| grep | published | [grep](pkgs/grep/README.md) | [`grep-3.12.1`](https://github.com/PodUtils/static-pkgs/releases/tag/grep-3.12.1) | source | owner |
| gzip | published | [gzip](pkgs/gzip/README.md) | [`gzip-1.15.1`](https://github.com/PodUtils/static-pkgs/releases/tag/gzip-1.15.1) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| incus | published | [incus](pkgs/incus/README.md) | [`incus-7.7.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/incus-7.7.0.1) | mirror | owner |
| inotify-tools | published | [inotify-tools](pkgs/inotify-tools/README.md) | [`inotify-tools-4.25.9.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/inotify-tools-4.25.9.0.1) | source | owner |
| iperf3 | published | [iperf3](pkgs/iperf3/README.md) | [`iperf3-3.22.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/iperf3-3.22.1.1) | source | owner |
| iproute2 | published | [iproute2](pkgs/iproute2/README.md) | [`iproute2-7.3.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/iproute2-7.3.0.1) | source | podnet, podinit (survey T-015), owner |
| iputils | published | [iputils](pkgs/iputils/README.md) | [`iputils-20250605.1`](https://github.com/PodUtils/static-pkgs/releases/tag/iputils-20250605.1) | source | owner |
| jq | published | [jq](pkgs/jq/README.md) | [`jq-1.8.2.2`](https://github.com/PodUtils/static-pkgs/releases/tag/jq-1.8.2.2) | source | issue #1 |
| kmod | published | [kmod](pkgs/kmod/README.md) | [`kmod-34.4.1`](https://github.com/PodUtils/static-pkgs/releases/tag/kmod-34.4.1) | source | owner |
| less | published | [less](pkgs/less/README.md) | [`less-710.1`](https://github.com/PodUtils/static-pkgs/releases/tag/less-710.1) | source | owner |
| libcap | published | [libcap](pkgs/libcap/README.md) | [`libcap-2.78.1`](https://github.com/PodUtils/static-pkgs/releases/tag/libcap-2.78.1) | source | owner |
| libcap-ng | published | [libcap-ng](pkgs/libcap-ng/README.md) | [`libcap-ng-1.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/libcap-ng-1.0.1) | source | owner |
| moreutils | published | [moreutils](pkgs/moreutils/README.md) | [`moreutils-0.70.2`](https://github.com/PodUtils/static-pkgs/releases/tag/moreutils-0.70.2) | source | owner |
| mtools | published | [mtools](pkgs/mtools/README.md) | [`mtools-4.0.50.1`](https://github.com/PodUtils/static-pkgs/releases/tag/mtools-4.0.50.1) | source | survey T-015 |
| nano | published | [nano](pkgs/nano/README.md) | [`nano-9.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/nano-9.3.1) | source | owner |
| nbdfuse | published | [libnbd](pkgs/libnbd/README.md) | [`libnbd-1.24.4`](https://github.com/PodUtils/static-pkgs/releases/tag/libnbd-1.24.4) | source | GitHub #42 (T-042) |
| net-tools | published | [net-tools](pkgs/net-tools/README.md) | [`net-tools-2.10.1`](https://github.com/PodUtils/static-pkgs/releases/tag/net-tools-2.10.1) | source | owner |
| netcat | published | [netcat](pkgs/netcat/README.md) | [`netcat-4.4.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/netcat-4.4.1.1) | source | owner |
| nftables | published | [nftables](pkgs/nftables/README.md) | [`nftables-1.1.7.1`](https://github.com/PodUtils/static-pkgs/releases/tag/nftables-1.1.7.1) | source | podnet, podinit (survey T-015) |
| node | published | [node](pkgs/node/README.md) | [`node-26.14.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/node-26.14.0.1) | source | podvm (COORD-277) |
| ntfs-3g | published | [ntfs-3g](pkgs/ntfs-3g/README.md) | [`ntfs-3g-2026.11.30`](https://github.com/PodUtils/static-pkgs/releases/tag/ntfs-3g-2026.11.30) | source | GitHub #42 (T-040) |
| openssh | published | [openssh](pkgs/openssh/README.md) | [`openssh-10.6.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/openssh-10.6.2.1) | source | podssh, podvm, podcrates, podinit, podrunner (survey T-015), owner |
| openssl | published | [openssl](pkgs/openssl/README.md) | [`openssl-4.1.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/openssl-4.1.1.1) | source | podssh, podcrates, podrunner, podvm (survey T-015), owner |
| openvpn | published | [openvpn](pkgs/openvpn/README.md) | [`openvpn-2.7.10.1`](https://github.com/PodUtils/static-pkgs/releases/tag/openvpn-2.7.10.1) | source | owner |
| passt | published | [passt](pkgs/passt/README.md) | [`passt-2026.10.02.2`](https://github.com/PodUtils/static-pkgs/releases/tag/passt-2026.10.02.2) | source | survey T-015 |
| patchelf | published | [patchelf](pkgs/patchelf/README.md) | [`patchelf-0.19.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/patchelf-0.19.3.1) | source | owner |
| pkgconf | published | [pkgconf](pkgs/pkgconf/README.md) | [`pkgconf-3.0.11.1`](https://github.com/PodUtils/static-pkgs/releases/tag/pkgconf-3.0.11.1) | source | owner |
| procps | published | [procps-ng](pkgs/procps-ng/README.md) | [`procps-ng-4.0.7.1`](https://github.com/PodUtils/static-pkgs/releases/tag/procps-ng-4.0.7.1) | source | owner |
| proot | published | [proot](pkgs/proot/README.md) | [`proot-5.5.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/proot-5.5.0.1) | source | owner |
| proot-rootless | published | [proot-rootless](pkgs/proot-rootless/README.md) | [`proot-rootless-5.4.0.4`](https://github.com/PodUtils/static-pkgs/releases/tag/proot-rootless-5.4.0.4) | source | owner (a helper of apptainer, T-031) |
| psmisc | published | [psmisc](pkgs/psmisc/README.md) | [`psmisc-23.7.1`](https://github.com/PodUtils/static-pkgs/releases/tag/psmisc-23.7.1) | source | owner |
| python3 | published | [python3](pkgs/python3/README.md) | [`python3-3.15.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/python3-3.15.2.1) | source | survey T-015 |
| qemu | published | [qemu](pkgs/qemu/README.md) | [`qemu-11.1.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/qemu-11.1.3.1) | source | podvm (COORD-277) |
| rclone | published | [rclone](pkgs/rclone/README.md) | [`rclone-1.76.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/rclone-1.76.0.1) | mirror | owner |
| ripgrep | published | [ripgrep](pkgs/ripgrep/README.md) | [`ripgrep-16.0.0.2`](https://github.com/PodUtils/static-pkgs/releases/tag/ripgrep-16.0.0.2) | source | issue #1 |
| rlwrap | published | [rlwrap](pkgs/rlwrap/README.md) | [`rlwrap-0.48.1`](https://github.com/PodUtils/static-pkgs/releases/tag/rlwrap-0.48.1) | source | owner |
| rsync | published | [rsync](pkgs/rsync/README.md) | [`rsync-3.5.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/rsync-3.5.2.1) | source | owner |
| rungvx | published | [gvx](pkgs/gvx/README.md) | [`gvx-0.37.10002026120700`](https://github.com/PodUtils/static-pkgs/releases/tag/gvx-0.37.10002026120700) | source | podvm (GitHub #33, T-032) |
| sed | published | [sed](pkgs/sed/README.md) | [`sed-4.10.1`](https://github.com/PodUtils/static-pkgs/releases/tag/sed-4.10.1) | source | owner |
| shadow | published | [shadow](pkgs/shadow/README.md) | [`shadow-4.20.4.1`](https://github.com/PodUtils/static-pkgs/releases/tag/shadow-4.20.4.1) | source | owner |
| shellcheck | published | [shellcheck](pkgs/shellcheck/README.md) | [`shellcheck-0.12.0`](https://github.com/PodUtils/static-pkgs/releases/tag/shellcheck-0.12.0) | mirror | all projects (survey T-015) |
| skopeo | published | [skopeo](pkgs/skopeo/README.md) | [`skopeo-1.25.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/skopeo-1.25.2.1) | source | podrunner, podos (survey T-015) |
| slirp4netns | published | [slirp4netns](pkgs/slirp4netns/README.md) | [`slirp4netns-1.3.7.1`](https://github.com/PodUtils/static-pkgs/releases/tag/slirp4netns-1.3.7.1) | source | owner |
| socat | published | [socat](pkgs/socat/README.md) | [`socat-1.8.1.3.2`](https://github.com/PodUtils/static-pkgs/releases/tag/socat-1.8.1.3.2) | source | issue #1 |
| sqlite | published | [sqlite](pkgs/sqlite/README.md) | [`sqlite-3.54.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/sqlite-3.54.1.1) | source | owner |
| squashfs-tools | published | [squashfs-tools](pkgs/squashfs-tools/README.md) | [`squashfs-tools-4.7.5.1`](https://github.com/PodUtils/static-pkgs/releases/tag/squashfs-tools-4.7.5.1) | source | survey T-015, owner |
| squashfs-tools-ng | published | [squashfs-tools-ng](pkgs/squashfs-tools-ng/README.md) | [`squashfs-tools-ng-1.3.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/squashfs-tools-ng-1.3.2.1) | source | owner |
| squashfuse | published | [squashfuse](pkgs/squashfuse/README.md) | [`squashfuse-0.6.5`](https://github.com/PodUtils/static-pkgs/releases/tag/squashfuse-0.6.5) | source | owner (a helper of apptainer, T-029) |
| sshpass | published | [sshpass](pkgs/sshpass/README.md) | [`sshpass-1.10.1`](https://github.com/PodUtils/static-pkgs/releases/tag/sshpass-1.10.1) | source | owner |
| strace | published | [strace](pkgs/strace/README.md) | [`strace-7.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/strace-7.3.1) | source | owner |
| sudo | published | [sudo](pkgs/sudo/README.md) | [`sudo-1.9.17.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/sudo-1.9.17.2.1) | source | owner |
| swtpm | published | [swtpm](pkgs/swtpm/README.md) | [`swtpm-0.10.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/swtpm-0.10.2.1) | source | podcrates, podssh (survey T-015) |
| tailcat | published | [tailcat](pkgs/tailcat/README.md) | [`tailcat-0.8.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/tailcat-0.8.0.1) | mirror | owner |
| tailscale | published | [tailscale](pkgs/tailscale/README.md) | [`tailscale-1.106.3.1`](https://github.com/PodUtils/static-pkgs/releases/tag/tailscale-1.106.3.1) | mirror | owner |
| tailscale-ws | published | [tailscale-ws](pkgs/tailscale-ws/README.md) | [`tailscale-ws-1.106.4.4`](https://github.com/PodUtils/static-pkgs/releases/tag/tailscale-ws-1.106.4.4) | source | GitHub #34 |
| tar | published | [tar](pkgs/tar/README.md) | [`tar-1.35.1`](https://github.com/PodUtils/static-pkgs/releases/tag/tar-1.35.1) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| tmux | published | [tmux](pkgs/tmux/README.md) | [`tmux-3.8.2`](https://github.com/PodUtils/static-pkgs/releases/tag/tmux-3.8.2) | source | issue #1 |
| tree | published | [tree](pkgs/tree/README.md) | [`tree-2.2.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/tree-2.2.1.1) | source | owner |
| uml-utilities | published | [uml-utilities](pkgs/uml-utilities/README.md) | [`uml-utilities-20070815`](https://github.com/PodUtils/static-pkgs/releases/tag/uml-utilities-20070815) | source | GitHub #42 (T-041) |
| unbound | published | [unbound](pkgs/unbound/README.md) | [`unbound-1.26.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/unbound-1.26.2.1) | source | podcrates, podssh (survey T-015) |
| util-linux | published | [util-linux](pkgs/util-linux/README.md) | [`util-linux-2.42.4.3`](https://github.com/PodUtils/static-pkgs/releases/tag/util-linux-2.42.4.3) | source | owner |
| util-linux-m-z | published | [util-linux-m-z](pkgs/util-linux-m-z/README.md) | [`util-linux-m-z-2.42.4`](https://github.com/PodUtils/static-pkgs/releases/tag/util-linux-m-z-2.42.4) | source | owner |
| vim | published | [vim](pkgs/vim/README.md) | [`vim-9.2.1456.1`](https://github.com/PodUtils/static-pkgs/releases/tag/vim-9.2.1456.1) | source | owner |
| virtiofsd | published | [virtiofsd](pkgs/virtiofsd/README.md) | [`virtiofsd-1.15.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/virtiofsd-1.15.0.1) | source | survey T-015 |
| vnstat | published | [vnstat](pkgs/vnstat/README.md) | [`vnstat-2.14.1`](https://github.com/PodUtils/static-pkgs/releases/tag/vnstat-2.14.1) | source | owner |
| websocat | published | [websocat](pkgs/websocat/README.md) | [`websocat-1.14.2.1`](https://github.com/PodUtils/static-pkgs/releases/tag/websocat-1.14.2.1) | mirror | survey T-015 |
| wget | published | [wget](pkgs/wget/README.md) | [`wget-1.25.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/wget-1.25.0.1) | source | owner |
| which | published | [which](pkgs/which/README.md) | [`which-2.26.1`](https://github.com/PodUtils/static-pkgs/releases/tag/which-2.26.1) | source | owner |
| wireguard-tools | published | [wireguard-tools](pkgs/wireguard-tools/README.md) | [`wireguard-tools-1.0.20260223.2`](https://github.com/PodUtils/static-pkgs/releases/tag/wireguard-tools-1.0.20260223.2) | source | podnet, podinit (survey T-015), owner |
| xclip | published | [xclip](pkgs/xclip/README.md) | [`xclip-0.13.2`](https://github.com/PodUtils/static-pkgs/releases/tag/xclip-0.13.2) | source | owner |
| xdotool | published | [xdotool](pkgs/xdotool/README.md) | [`xdotool-4.20260303.1.1`](https://github.com/PodUtils/static-pkgs/releases/tag/xdotool-4.20260303.1.1) | source | owner |
| xorriso | published | [xorriso](pkgs/xorriso/README.md) | [`xorriso-1.5.8.1`](https://github.com/PodUtils/static-pkgs/releases/tag/xorriso-1.5.8.1) | source | survey T-015 |
| xz | published | [xz](pkgs/xz/README.md) | [`xz-5.8.4.2`](https://github.com/PodUtils/static-pkgs/releases/tag/xz-5.8.4.2) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| zig | published | [zig](pkgs/zig/README.md) | [`zig-0.17.1`](https://github.com/PodUtils/static-pkgs/releases/tag/zig-0.17.1) | mirror | podcrates, podssh, podnet, podvm, podos (survey T-015) |
| zip | published | [gzip](pkgs/gzip/README.md) | [`gzip-1.15.1`](https://github.com/PodUtils/static-pkgs/releases/tag/gzip-1.15.1) | source | owner |
| zstd | published | [zstd](pkgs/zstd/README.md) | [`zstd-1.6.0.1`](https://github.com/PodUtils/static-pkgs/releases/tag/zstd-1.6.0.1) | source | podrunner, podvm, podcrates, podos (survey T-015), owner |
| qemu-system-x86_64 with TCG PCID | test-build | [qemu-pcid](pkgs/qemu-pcid/README.md) | - | source | podvm (COORD-281) |
| qemu-user with a translation cache | test-build | [qemu-pcache](pkgs/qemu-pcache/README.md) | - | source | podvm (COORD-282) |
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
* A script of an archive (a file with `#!`) needs its interpreter on the
  host. `pkgs/NAME/scripts.txt` lists each one with its interpreter and
  the reason to keep it, and the body of the release copies the list. A
  script has no bare asset. The policy (T-022): keep a command in POSIX
  sh (it needs `/bin/sh`); keep a script of another interpreter only when
  it is the main interface of the package (`wg-quick`, bash); keep a file
  of a library that the interpreter of the package reads; remove each
  other script. `scripts/check-scripts.py` fails the build on a script
  that `scripts.txt` does not list.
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
                       (keys/allowed_signers: the SSH keys of the
                       taggers of the signed git tags, tag_check of
                       scripts/pkglib.sh and scripts/mirror.sh)
pkgs/NAME/scripts.txt  each script (#!) of the archives: its interpreter
                       and why the archive keeps it (T-022)
scripts/pkg.py         reads and checks each pkg.toml
scripts/build.sh       runs build.script in the pinned container
scripts/check-scripts.py  checks each script of the archives against
                       scripts.txt (build.sh runs it)
scripts/assemble.sh    the assets of each host, SHA256SUMS, the notes
scripts/image.sh       the FROM scratch image of a release, and its check
scripts/mirror.sh      the build of a mirror package ([mirror] of pkg.toml)
scripts/mirror-check.sh  the check of a mirror package
scripts/catalog.py     checks catalog/tools.toml, writes the table above
scripts/bump-tailscale-ws.py  updates pkgs/tailscale-ws to the latest
                       stable tag of upstream (T-033)
scripts/bump_tailscale_ws_toml.py  the pkg.toml part of
                       bump-tailscale-ws.py
.github/workflows/     release.yml (build and publish), lint.yml,
                       tailscale-ws-upstream.yml (the scheduled publish
                       of tailscale-ws)
```

The container gets `pkgs/NAME/` read-only at `/recipe`, an empty `/out`,
and the values of `python3 -I scripts/pkg.py env pkgs/NAME RELEASE ARCH`.
It writes the assets of its host to `/out/dist` and the source to
`/out/source`. The container is of the platform of the host: a foreign
host runs under qemu-user (`scripts/binfmt.sh`). A host in `build.cross`
of `pkg.toml` (node) builds in the container of amd64 with a cross
compiler, and qemu-user runs only the programs of the host.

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
