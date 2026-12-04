#!/bin/sh
# Check the assets of a build of git on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/git/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED). The archive holds ./bin/git,
# ./libexec/git-core/ with git-remote-https, and
# ./share/git-core/templates/; each ELF file in it is static. git reports
# the version of pkg.toml, and finds its exec path relative to its binary
# (RUNTIME_PREFIX). git makes a repository and a commit, and reads it over
# file:// (ls-remote, clone). git-remote-https runs and has nghttp2
# (HTTP/2); git-http-push (expat) runs. When the runner can connect to
# github.com, git ls-remote reads a repository over HTTPS and libcurl
# offers h2 in ALPN: a failure of TLS stops the check, a failure of the
# network does not. git
# runs in a scratch container (no file but the archive, no network). Each
# file of the static links with a copyleft licence has its source asset in
# DIST/../source (scripts/pkg.py linked).
set -eu
[ "$#" -eq 3 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
dist=$1 release=$2 arch=$3
: "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
here=$(cd "$(dirname "$0")" && pwd)
version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
work=$(mktemp -d)
image=
cleanup() {
    [ -z "$image" ] || docker rmi -f "$image" > /dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
die() { echo "check: $*" >&2; exit 1; }

a=$dist/git-$release-linux-$arch.tar.gz
[ -f "$a" ] || die "no asset $a"
tar -tzf "$a" > "$work/members.txt"
for m in ./bin/git ./libexec/git-core/git-remote-https ./libexec/git-core/git-remote-http \
    ./libexec/git-core/git-http-push \
    ./bin/git-upload-pack ./share/git-core/templates/description; do
    grep -qx "$m" "$work/members.txt" || die "$a has no $m"
done
grep -v -e '^\./$' -e '^\./bin/' -e '^\./libexec/' -e '^\./share/$' -e '^\./share/git-core/' "$work/members.txt" &&
    die "$a holds files out of bin/, libexec/ and share/git-core/ (above)"
mkdir "$work/root"
tar -xzf "$a" -C "$work/root"
root=$work/root
find "$root" -type f | sort > "$work/files.txt"
n=0
while read -r f; do
    [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
    sh "$CHECK_STATIC" "$f" > /dev/null
    n=$((n + 1))
done < "$work/files.txt"
[ "$n" -gt 2 ] || die "$a has $n ELF files"
echo "check: $n ELF files of $a are static"

git=$root/bin/git
line=$("$git" --version)
[ "$line" = "git version $version" ] || die "git reports '$line', not git version $version"
echo "check: git: $line"
[ "$("$git" --exec-path)" = "$root/libexec/git-core" ] || die "git --exec-path is $("$git" --exec-path)"
echo "check: git --exec-path is libexec/git-core of the archive (RUNTIME_PREFIX)"

# A repository, a commit, and the reads of it over file://. No
# configuration of the host.
export HOME="$work/home" GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=check GIT_AUTHOR_EMAIL=check@example.invalid
export GIT_COMMITTER_NAME=check GIT_COMMITTER_EMAIL=check@example.invalid
mkdir -p "$HOME"
"$git" init -q -b main "$work/repo"
[ -f "$work/repo/.git/description" ] || die "git init copies no template"
echo one > "$work/repo/a.txt"
"$git" -C "$work/repo" add a.txt
"$git" -C "$work/repo" commit -q -m one
head=$("$git" -C "$work/repo" rev-parse HEAD)
got=$("$git" ls-remote "file://$work/repo" refs/heads/main | cut -f1)
[ "$got" = "$head" ] || die "git ls-remote file:// gives '$got', not $head"
"$git" clone -q "file://$work/repo" "$work/clone"
[ "$(cat "$work/clone/a.txt")" = one ] || die "git clone over file:// gives another a.txt"
"$git" -C "$work/clone" fsck --strict --no-progress > /dev/null || die "git fsck of the clone fails"
echo "check: git init, commit, ls-remote and clone over file:// pass"

# git-remote-https runs (with no URL it gives its usage).
"$root/libexec/git-core/git-remote-https" > "$work/remote.out" 2>&1 || true
grep -q 'remote-curl: usage' "$work/remote.out" || { cat "$work/remote.out" >&2; die "git-remote-https does not run"; }
grep -aq 'nghttp2/' "$root/libexec/git-core/git-remote-https" || die "git-remote-https has no nghttp2 (HTTP/2)"
echo "check: git-remote-https runs and has nghttp2"
"$root/libexec/git-core/git-http-push" > "$work/push.out" 2>&1 || true
grep -q 'usage: git http-push' "$work/push.out" || { cat "$work/push.out" >&2; die "git-http-push does not run"; }
echo "check: git-http-push runs"
url=https://github.com/git/git.git
rc=0
GIT_TRACE_CURL="$work/trace.txt" timeout 120 "$git" ls-remote "$url" "refs/tags/v$version" > "$work/https.out" \
    2> "$work/https.err" || rc=$?
if [ "$rc" = 0 ]; then
    grep -q "	refs/tags/v$version\$" "$work/https.out" || die "git ls-remote $url gives no tag v$version"
    grep -q 'ALPN: curl offers h2' "$work/trace.txt" || die "libcurl does not offer HTTP/2 (h2) in ALPN"
    echo "check: libcurl offers h2 in ALPN"
    echo "check: git ls-remote over HTTPS: $(cat "$work/https.out")"
elif grep -qi -e 'certificate' -e 'ca cert' -e 'local issuer' "$work/https.err"; then
    cat "$work/https.err" >&2
    die "git ls-remote $url fails at TLS (above)"
else
    echo "check: no network to $url: the test over HTTPS does not run ($(head -1 "$work/https.err"))"
fi

# git in a scratch image: no libc, no file of the host.
if command -v docker > /dev/null 2>&1; then
    image=static-pkgs-check-git:$$
    tar -C "$root" -cf - . | docker import - "$image" > /dev/null
    line=$(docker run --rm --network none "$image" /bin/git --version)
    [ "$line" = "git version $version" ] || die "git reports '$line' in a scratch container"
    got=$(docker run --rm --network none "$image" /bin/git --exec-path)
    [ "$got" = /libexec/git-core ] || die "git --exec-path is '$got' in a scratch container"
    docker run --rm --network none "$image" /bin/git init -q /repo || die "git init fails in a scratch container"
    echo "check: git in a scratch container: $line, git init passes"
else
    echo "check: no docker: the test in a scratch container does not run"
fi

python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/git-$release-linux-$arch.linked.txt" "$dist/../source"
echo "check: git $release linux-$arch: the assets pass"
