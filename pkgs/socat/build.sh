#!/bin/sh
# Build the fully static socat in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* values of scripts/pkg.py env,
# PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   socat-VERSION.tar.xz                the git archive of the pinned commit
# and /out/dist (the assets of this host):
#   socat-RELEASE-linux-ARCH.tar.gz     ./bin/socat
#   socat-RELEASE-linux-ARCH.linked.txt  each input file of the static link
#   socat-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "socat: $*"; }
die() { echo "socat: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
case $(uname -m) in
    x86_64) arch=amd64 ;;
    aarch64) arch=arm64 ;;
    *) die "no host $(uname -m)" ;;
esac
[ "$arch" = "$PKG_ARCH" ] || die "the container runs on $arch, not on $PKG_ARCH"

retry apk update
retry apk upgrade
# The build of socat: a C compiler, make, the headers of Linux, and
# autoconf (the commit has configure.ac, not configure). No OpenSSL and no
# readline: no library of Alpine but musl and the runtime of GCC is in the
# link. python3 runs link-inputs.py.
retry apk add gcc make musl-dev linux-headers autoconf
retry apk add binutils curl file git gzip python3 tar xz

src=/work/src
name=socat-$PKG_VERSION.tar.xz
tree=$src/socat-$PKG_VERSION
mkdir -p "$src" /work/maps /out/dist /out/source

# The tag is the commit. The source asset is the git archive of the
# commit (one thread of xz: the same bytes on each host), and the build
# compiles the files of the asset.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
say "$PKG_SOURCE_REPO $PKG_SOURCE_REF is $PKG_SOURCE_COMMIT"
git -C /work/git archive --prefix="socat-$PKG_VERSION/" "$PKG_SOURCE_COMMIT" | xz -T1 -9 > "/out/source/$name"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git
tar -xJf "/out/source/$name" -C "$src"
[ "$(cat "$tree/VERSION")" = "\"$PKG_VERSION\"" ] || die "the commit holds the version $(cat "$tree/VERSION")"

# configure takes BUILD_DATE from SOURCE_DATE_EPOCH. -static for the link
# of each program; GNU ld writes the map of the link of socat to
# /work/maps/socat.map.
cd "$tree"
autoconf
./configure --disable-openssl --disable-readline --disable-libwrap \
    LDFLAGS="-static -Wl,-Map=/work/maps/"
make -j"$(nproc)" socat
[ -x "$tree/socat" ] || die "no socat"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
bin=$stage/bin/socat
mkdir -p "$stage/bin"
cp "$tree/socat" "$bin"
chmod 0755 "$bin"
strip "$bin"
readelf -lW "$bin" | grep -q 'Requesting program interpreter' && die "socat asks for a program interpreter"
readelf -dW "$bin" | grep -q '(NEEDED)' && die "socat has a NEEDED entry"
file "$bin"
"$bin" -V | grep -q "^socat version $PKG_VERSION on " || die "socat does not report the version $PKG_VERSION"
[ "$(echo hello | "$bin" -u STDIN STDOUT)" = hello ] || die "socat does not copy STDIN to STDOUT"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/socat-$suffix.tar.gz"
gzip -t "/out/dist/socat-$suffix.tar.gz"

# Each input file of the link of socat: its owner (socat: the tree of the
# source asset; apk:NAME: a package of Alpine), its version, its licence
# and its source asset (scripts/pkg.py linked checks it).
apk list --installed > /work/apk.list
python3 -I /scripts/link-inputs.py /work/maps/socat.map "$tree" > /work/inputs.txt
{
    echo "# The input files of the static link of socat."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            "$tree"/*) printf '%s\tsocat\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
            *)
                pv=$(apk info -W "$f" 2> /dev/null | sed -n 's/.* is owned by //p')
                [ -n "$pv" ] || die "no owner of the input $f of the link"
                pn=$(echo "$pv" | sed -E 's/-[0-9][^-]*-r[0-9]+$//')
                lic=$(awk -v p="$pv " 'index($0, p) == 1' /work/apk.list |
                    sed -n 's/^[^(]*(\(.*\)) \[installed\]$/\1/p')
                printf '%s\tapk:%s\t%s\t%s\t-\n' "$f" "$pn" "${pv#"$pn"-}" "${lic:-unknown}"
                ;;
        esac
    done < /work/inputs.txt
} > "/out/dist/socat-$suffix.linked.txt"
grep -q "	socat	" "/out/dist/socat-$suffix.linked.txt" || die "linked.txt has no file of socat"
cat "/out/dist/socat-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of socat $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# socat $PKG_SOURCE_REF $PKG_SOURCE_COMMIT. The libraries of the link: socat-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/socat-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
