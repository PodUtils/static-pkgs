#!/bin/sh
# Build the fully static jq in the pinned Alpine container
# (scripts/build.sh starts it).
#
# In: /recipe (this directory, read-only), /scripts (scripts/ of the
# repository, read-only), the PKG_* values of scripts/pkg.py env,
# PKG_OUT_OWNER (UID:GID of the files of /out).
# Out: /out/source (the source, the same bytes on each host):
#   jq-VERSION.tar.gz, jq-VERSION.tar.gz.asc  the release tarball of
#                                       upstream and its signature
# and /out/dist (the assets of this host):
#   jq-RELEASE-linux-ARCH.tar.gz        ./bin/jq
#   jq-RELEASE-linux-ARCH.linked.txt    each input file of the static link
#   jq-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu

say() { echo "jq: $*"; }
die() { echo "jq: $*" >&2; exit 1; }

# Run a command again after a failure of the network: 5 times at most.
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}

# Check the detached signature SIG of FILE by the key keys/SIGNER.asc.
# SIGNER is the fingerprint of the primary key; a subkey can sign.
verify() {
    gpg --dearmor < "/recipe/keys/$3.asc" > /work/signer.gpg
    gpgv --status-fd 1 --keyring /work/signer.gpg "$1" "$2" > /work/gpgv.status ||
        die "the signature $1 of $2 does not verify"
    awk -v k="$3" '$2 == "VALIDSIG" && ($3 == k || $NF == k) { ok = 1 } END { exit !ok }' /work/gpgv.status ||
        die "the signature $1 of $2 is not by $3"
    say "$(basename "$2"): signature of $3 passes"
}

: "${PKG_VERSION:?}" "${PKG_RELEASE:?}" "${PKG_ARCH:?}"
: "${PKG_SOURCE_REPO:?}" "${PKG_SOURCE_REF:?}" "${PKG_SOURCE_COMMIT:?}"
: "${PKG_SOURCE_TARBALL:?}" "${PKG_SOURCE_TARBALL_SHA256:?}"
: "${PKG_SOURCE_SIGNATURE:?}" "${PKG_SOURCE_SIGNER:?}"
# shellcheck source=/dev/null # scripts/host.sh, at /scripts in the container.
. /scripts/host.sh
host_check

retry apk update
retry apk upgrade
# The build of jq: a C compiler and make. The tarball holds configure and
# the source of Oniguruma; no library of Alpine but musl and the runtime
# of GCC is in the link. python3 runs link-inputs.py.
retry apk add gcc make musl-dev automake
retry apk add binutils curl diffutils file git gpg gpgv gzip python3 tar

src=/work/src
name=$(basename "$PKG_SOURCE_TARBALL")
sig=$(basename "$PKG_SOURCE_SIGNATURE")
tree=$src/jq-$PKG_VERSION
mkdir -p "$src" /work/maps /out/dist /out/source

# The SHA-256 of pkg.toml and the signature of the release key.
retry curl -qfsSL --max-time 900 -o "/out/source/$name" "$PKG_SOURCE_TARBALL"
retry curl -qfsSL --max-time 60 -o "/out/source/$sig" "$PKG_SOURCE_SIGNATURE"
(cd /out/source && echo "$PKG_SOURCE_TARBALL_SHA256  $name" | sha256sum -c - > /dev/null) ||
    die "$name has another SHA-256 than $PKG_SOURCE_TARBALL_SHA256"
verify "/out/source/$sig" "/out/source/$name" "$PKG_SOURCE_SIGNER"
tar -xzf "/out/source/$name" -C "$src"
[ -d "$tree" ] || die "$name has no jq-$PKG_VERSION/"

# The tag is the commit, and each file of the commit has the same bytes in
# the tarball. The tarball adds the files of autotools. One file differs
# in kind: docs/content/manual/manual.yml is a symbolic link in the commit
# and a copy of its target in the tarball; the bytes must be the same.
git init -q /work/git
git -C /work/git remote add origin "$PKG_SOURCE_REPO"
retry git -C /work/git fetch -q --depth=1 origin "refs/tags/$PKG_SOURCE_REF:refs/tags/$PKG_SOURCE_REF"
got=$(git -C /work/git rev-parse "refs/tags/$PKG_SOURCE_REF^{commit}")
[ "$got" = "$PKG_SOURCE_COMMIT" ] || die "$PKG_SOURCE_REF is the commit $got, not the pin $PKG_SOURCE_COMMIT"
mkdir -p /work/tree
git -C /work/git archive "$PKG_SOURCE_COMMIT" | tar -x -C /work/tree
rc=0
diff -rq --no-dereference /work/tree "$tree" > /work/tree.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of the commit and the tarball failed with exit $rc"
manual=docs/content/manual/manual.yml
if grep -v -e '^Only in ' \
    -e "^File /work/tree/$manual is a symbolic link while file $tree/$manual is a regular file\$" /work/tree.diff; then
    die "the tarball and the commit $PKG_SOURCE_COMMIT differ (above)"
fi
cmp "/work/tree/$manual" "$tree/$manual" || die "$manual of the tarball is not the target of the link"
say "$PKG_SOURCE_REF is $PKG_SOURCE_COMMIT; each file of it is in $name with the same bytes"

# The submodule vendor/oniguruma: the commit of the gitlink, from the URL
# of .gitmodules. Each file of it has the same bytes in the tarball.
onig=$(git -C /work/git ls-tree "$PKG_SOURCE_COMMIT" vendor/oniguruma | awk '$2 == "commit" { print $3 }')
echo "$onig" | grep -Eqx '[0-9a-f]{40}' || die "the commit has no gitlink vendor/oniguruma"
onig_url=$(git -C /work/tree config -f .gitmodules submodule.vendor/oniguruma.url)
git init -q /work/onig
git -C /work/onig remote add origin "$onig_url"
retry git -C /work/onig fetch -q --depth=1 origin "$onig"
mkdir -p /work/onig-tree
git -C /work/onig archive "$onig" | tar -x -C /work/onig-tree
rc=0
diff -rq --no-dereference /work/onig-tree "$tree/vendor/oniguruma" > /work/onig.diff || rc=$?
[ "$rc" -le 1 ] || die "diff of Oniguruma and the tarball failed with exit $rc"
if grep -v '^Only in ' /work/onig.diff; then
    die "vendor/oniguruma of the tarball and $onig_url $onig differ (above)"
fi
say "vendor/oniguruma is $onig_url $onig; each file of it is in $name with the same bytes"
SOURCE_DATE_EPOCH=$(git -C /work/git log -1 --format=%ct "$PKG_SOURCE_COMMIT")
export SOURCE_DATE_EPOCH
rm -rf /work/git /work/tree /work/onig /work/onig-tree

# --enable-all-static: libtool links jq with -all-static. GNU ld writes
# the map of the link of jq to /work/maps/jq.map.
cd "$tree"
# config.guess and config.sub of automake: the files of vendor/oniguruma
# (2020-08-17) do not know loongarch64. Reproduce: build jq 1.8.2 in the
# Alpine minirootfs of loongarch64; configure of oniguruma stops.
find . \( -name config.guess -o -name config.sub \) -exec sh -c \
    'for f; do cp /usr/share/automake-*/"$(basename "$f")" "$f"; done' sh {} +
./configure --disable-shared --enable-static --enable-all-static \
    --with-oniguruma=builtin --disable-docs --disable-valgrind \
    LDFLAGS=-Wl,-Map=/work/maps/
make -j"$(nproc)"
[ -x "$tree/jq" ] || die "no jq"
cd /

suffix=$PKG_RELEASE-linux-$PKG_ARCH
stage=/work/stage
mkdir -p "$stage/bin"
cp "$tree/jq" "$stage/bin/jq"
chmod 0755 "$stage/bin/jq"
strip "$stage/bin/jq"
readelf -lW "$stage/bin/jq" | grep -q 'Requesting program interpreter' && die "jq asks for a program interpreter"
readelf -dW "$stage/bin/jq" | grep -q '(NEEDED)' && die "jq has a NEEDED entry"
file "$stage/bin/jq"
[ "$("$stage/bin/jq" --version)" = "jq-$PKG_VERSION" ] || die "jq does not report jq-$PKG_VERSION"
[ "$(echo '{"a":"xyz"}' | "$stage/bin/jq" -c '.a | test("y+")')" = true ] || die "jq fails a regular expression"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    --mtime="@$SOURCE_DATE_EPOCH" -C "$stage" -cf - . | gzip -n -9 > "/out/dist/jq-$suffix.tar.gz"
gzip -t "/out/dist/jq-$suffix.tar.gz"

# Each input file of the link of jq: its owner (jq: the tree of the
# tarball; apk:NAME: a package of Alpine), its version, its licence and
# its source asset (scripts/pkg.py linked checks it).
apk list --installed > /work/apk.list
python3 -I /scripts/link-inputs.py /work/maps/jq.map "$tree" > /work/inputs.txt
{
    echo "# The input files of the static link of jq."
    echo "# FILE<TAB>OWNER<TAB>VERSION<TAB>LICENCE<TAB>SOURCE"
    while read -r f; do
        case $f in
            "$tree"/*) printf '%s\tjq\t%s\t-\t%s\n' "$f" "$PKG_VERSION" "$name" ;;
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
} > "/out/dist/jq-$suffix.linked.txt"
grep -q "	jq	" "/out/dist/jq-$suffix.linked.txt" || die "linked.txt has no file of jq"
cat "/out/dist/jq-$suffix.linked.txt"

{
    echo "# The packages of Alpine in the build of jq $PKG_RELEASE on linux-$PKG_ARCH."
    echo "# jq $PKG_SOURCE_REF $PKG_SOURCE_COMMIT. The libraries of the link: jq-$suffix.linked.txt."
    echo "# Each line: package-version arch {origin} (licence) [installed]."
    sort /work/apk.list
} > "/out/dist/jq-$suffix.components.txt"

[ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /out
ls -l /out/dist /out/source
