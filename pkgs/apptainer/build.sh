#!/bin/sh
# shellcheck disable=SC2154 # pkglib.sh sets tree, dir, deps and src.
# Build the static Apptainer in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common
# functions; gowrap.sh gives each Go link its map of GNU ld.
#
# Out: /out/source: the tarball of Apptainer (with vendor/), the patch,
# and the tarball of libseccomp with its signature. /out/dist:
#   apptainer-RELEASE-linux-ARCH.tar.gz  the installed tree of PREFIX
#       (./bin, ./etc/apptainer, ./libexec/apptainer, ./share, ./var)
#   apptainer-RELEASE-linux-ARCH.linked.txt  each input of the links and
#       each Go module
#   apptainer-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh

# bash: the scripts of the Makefile of Apptainer (makeit/gengodep).
# gperf: the build of libseccomp.
start go bash gperf
pkg_source
apply_patches
dep_ac libseccomp CFLAGS="-O2 -fPIC"

# Go: the vendored modules of the tarball, no download of a module or a
# toolchain, cgo (the C code of starter and libseccomp-golang). The
# Makefile runs "go clean -cache" before the build of starter: the build
# cache of Go is in /work, not in the shared cache of scripts/prelude.sh.
export GOPATH=/work/gopath GOTOOLCHAIN=local GOFLAGS=-mod=vendor GOPROXY=off CGO_ENABLED=1
GOCACHE=/work/gocache
GOWRAP_REAL=$(command -v go)
GOWRAP_CNI_VERSION=$(sed -n 's|^# github.com/containernetworking/plugins \(v[0-9.]*\)$|\1|p' "$tree/vendor/modules.txt")
[ -n "$GOWRAP_CNI_VERSION" ] || die "vendor/modules.txt has no module of the CNI plugins"
export GOCACHE GOWRAP_REAL GOWRAP_CNI_VERSION
mkdir -p /work/bin /work/build
install -m 0755 /recipe/gowrap.sh /work/bin/go
PATH=/work/bin:$PATH

# The configuration: no setuid (starter-suid stops the relocation), no
# libsubid (Apptainer reads /etc/subuid and /etc/subgid itself), seccomp
# and the CNI plugins (the default). PREFIX /usr/local holds each path:
# when the files are in another directory, apptainer and starter find
# their prefix from the path of their program (internal/pkg/buildcfg).
# The links: static PIE with musl (static on ppc64le: the Makefile of
# Apptainer builds no PIE there).
cd "$tree"
./mconfig -v --without-suid --without-libsubid -b /work/build/builddir --prefix=/usr/local \
    --sysconfdir=/usr/local/etc --localstatedir=/usr/local/var
static=-static-pie
[ "$PKG_ARCH" != ppc64le ] || static=-static
make -C /work/build/builddir -j"$(nproc)" V= GO_EXTLDFLAGS="-Wl,-z,relro,-z,now $static"
make -C /work/build/builddir install V= DESTDIR=/work/dst GO_EXTLDFLAGS="-Wl,-z,relro,-z,now $static"
cd /
cp -a /work/dst/usr/local/. /work/stage/

# The helper programs of other packages of static-pkgs: a relative link
# libexec/apptainer/bin/NAME -> ../../../bin/PROGRAM (NAME:PROGRAM; the
# same name when no PROGRAM). Apptainer looks for a helper first in
# libexec/apptainer/bin. When a consumer unpacks the archive of the
# helper into the same PREFIX, the link finds it; else Apptainer looks in
# PATH. proot is the program proot-rootless of pkgs/proot-rootless (the
# persistent chown of user.rootlesscontainers).
for h in squashfuse_ll squashfuse fuse2fs fuse-overlayfs gocryptfs mksquashfs unsquashfs archivemount \
    proot:proot-rootless; do
    n=${h%%:*}
    [ ! -e "/work/stage/libexec/apptainer/bin/$n" ] || die "libexec/apptainer/bin/$n is in the install"
    ln -s "../../../bin/${h#*:}" "/work/stage/libexec/apptainer/bin/$n"
done
stage_check
b=/work/stage/bin
[ -L $b/singularity ] || die "no link bin/singularity"
[ -x /work/stage/libexec/apptainer/bin/starter ] || die "no starter"
for p in bridge host-local loopback ptp macvlan ipvlan firewall portmap; do
    line=$("/work/stage/libexec/apptainer/cni/$p" 2>&1 | head -n1)
    [ "$line" = "CNI $p plugin $GOWRAP_CNI_VERSION" ] || die "the CNI plugin $p gives '$line'"
done
[ -f /work/stage/etc/apptainer/apptainer.conf ] || die "no etc/apptainer/apptainer.conf"
[ ! -e /work/stage/libexec/apptainer/lib/offsetpreload.so ] || die "offsetpreload.so is in the install"
line=$($b/apptainer --version)
[ "$line" = "apptainer version $PKG_VERSION" ] || die "apptainer --version gives '$line'"
$b/apptainer buildcfg | grep -qx 'PREFIX=/usr/local' || die "apptainer buildcfg gives no PREFIX=/usr/local"
pack apptainer /work/stage
linked dep:libseccomp

# Each Go module of each program (go version -m): owner apptainer (the
# module of Apptainer, "(devel)", and vendor/ of the tarball), apk:go (the
# standard library). The main module of a CNI plugin is the vendored
# module of the plugins; starter (a file list) has none.
l=/out/dist/apptainer-$PKG_RELEASE-linux-$PKG_ARCH.linked.txt
goroot=$(go env GOROOT)
gopv=$(apk info -W "$goroot/src/runtime/proc.go" 2> /dev/null | sed -n 's/.* is owned by //p')
[ -n "$gopv" ] || die "no package of $goroot"
golic=$(awk -v p="$gopv " 'index($0, p) == 1' /work/apk.list | sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
find /work/stage -type f -perm -u+x | sort | while read -r f; do
    go version -m "$f" 2> /dev/null || true
done | awk -F '\t' '$2 == "mod" || $2 == "dep" { print $2, $3, $4 }' | sort -u -k 2,3 > /work/modules.txt
asset=$(basename "$PKG_SOURCE_TARBALL")
{
    echo "# The Go modules of the programs (go version -m)."
    while read -r _ mod ver; do
        if [ "$mod $ver" = "github.com/apptainer/apptainer (devel)" ]; then
            ver=$PKG_SOURCE_REF
        else
            grep -qx "# $mod $ver" "$tree/vendor/modules.txt" || die "$mod $ver is not in vendor/modules.txt"
        fi
        printf '%s@%s\tapptainer\t%s\t-\t%s\n' "$mod" "$ver" "$ver" "$asset"
    done < /work/modules.txt
    printf '%s\tapk:go\t%s\t%s\t-\n' "$goroot/src" "${gopv#go-}" "${golic:-unknown}"
} >> "$l"
grep -q '^github.com/containernetworking/plugins@' "$l" || die "linked.txt has no module of the CNI plugins"
say "linked.txt: $(grep -vc '^#' "$l") lines"
finish
