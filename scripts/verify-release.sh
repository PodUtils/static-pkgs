#!/bin/sh
# Verify one published release of PodUtils/static-pkgs after the publish
# (T-021).
#
#   sh scripts/verify-release.sh [--run-checks] [--check-hosts H,...] TAG [DIR]
#
# DIR (a new or empty directory; default a new directory of mktemp) gets:
# assets/ (each asset of the release), x/ (each archive, unpacked),
# results.tsv (one line SCOPE CHECK STATE DETAIL for each result) and the
# logs. The command:
#
# 1. reads the list of the assets from the API of GitHub (gh api with
#    GH_TOKEN, else forge.web.pkgforge.dev, else api.github.com) and
#    downloads each asset from the release page;
# 2. checks each asset against SHA256SUMS, and against the digest and the
#    size that the API gives (sums, digest);
# 3. runs `pod-release verify --all` of podcrates (the signature of
#    SHA256SUMS, each file, release-index.json) when the release has
#    SHA256SUMS.sigstore.json (bundle), and `pod-release sums --all`
#    (each file and release-index.json) when it has release-index.json
#    (index). A release with no bundle or no index has the fault absent;
# 4. unpacks each NAME-RELEASE-linux-HOST.tar.gz and runs check-static.sh
#    of podcrates on each ELF member of the machine of its host and each
#    bare asset (static); for a Windows pseudo-host (windows-amd64), runs
#    scripts/check-pe.py on each .exe of NAME-RELEASE-HOST.zip (static);
# 5. checks the bare assets with the rule of scripts/assemble.sh and
#    pkg.toml at the tag (bare; scripts/verify_release.py bare);
# 6. with --run-checks, runs the check.sh of pkg.toml at the tag for each
#    host (or each host of --check-hosts), as the step Check of
#    release.yml does. A foreign host needs qemu-user in binfmt_misc
#    (scripts/binfmt.sh); a host that this machine cannot run is
#    untested. Each line "check: ..." gets a state: pass, skip-env (the
#    check prints an environmental skip) or fail (check).
#
# A package with moved-to in pkg.toml (at the tag, else on this checkout;
# T-018) makes no new release here: a fault of bundle, index or bare is
# frozen, not a fault. A fault of sums, digest, static or check stays.
# It prints a matrix of the hosts and the checks, then each fault.
# The pins of podcrates (PODCRATES_TAG, CHECK_STATIC_SHA256,
# POD_RELEASE_SHA256) come from .github/workflows/release.yml.
# VERIFY_REPO: the repository (default PodUtils/static-pkgs).
# VERIFY_CHECK_TIMEOUT: the time limit of one check.sh in seconds (3600).
#
# Exit 0: no fault. 1: a fault (fail or absent). 64: a usage error.
# 69: the network (the API, a download or the tag) failed after 5 tries.
set -eu
usage() {
    echo "usage: verify-release.sh [--run-checks] [--check-hosts H,...] TAG [DIR]" >&2
    exit 64
}
run_checks='' check_hosts=''
while [ "$#" -gt 0 ]; do
    case $1 in
        --run-checks) run_checks=1; shift ;;
        --check-hosts) [ "$#" -ge 2 ] || usage; check_hosts=$(echo "$2" | tr ',' ' '); shift 2 ;;
        --) shift; break ;;
        -*) usage ;;
        *) break ;;
    esac
done
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then usage; fi
tag=$1
root=$(cd "$(dirname "$0")/.." && pwd)
repo=${VERIFY_REPO:-PodUtils/static-pkgs}
helper() { python3 -I "$root/scripts/verify_release.py" "$@"; }
net() { echo "verify: $*" >&2; exit 69; }
tab=$(printf '\t')
candidates=$(helper tag-names "$tag") || exit 64
if [ -n "${2:-}" ]; then dir=$2; else dir=$(mktemp -d "${TMPDIR:-/tmp}/verify-$tag.XXXXXX"); fi
mkdir -p "$dir"
[ -z "$(ls -A "$dir")" ] || { echo "verify: $dir is not empty" >&2; exit 64; }
dir=$(cd "$dir" && pwd)
mkdir "$dir/assets" "$dir/x" "$dir/tools" "$dir/api"
res=$dir/results.tsv
: > "$res"
add() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$res"; }
retry() {
    r_n=1
    until "$@"; do
        [ "$r_n" -lt 5 ] || return 1
        sleep $((r_n * 5))
        r_n=$((r_n + 1))
    done
}

# The recipe at the tag: pkg.toml gives the hosts and the rule of the
# bare assets of this release.
if ! git -C "$root" rev-parse -q --verify "refs/tags/$tag^{commit}" > /dev/null; then
    retry git -C "$root" fetch -q --no-tags "https://github.com/$repo.git" "refs/tags/$tag:refs/tags/$tag" ||
        net "cannot fetch the tag $tag of $repo"
fi
name='' release=''
while IFS=$tab read -r n r; do
    if git -C "$root" cat-file -e "$tag:pkgs/$n/pkg.toml" 2> /dev/null; then
        name=$n release=$r
        break
    fi
done << EOF
$candidates
EOF
[ -n "$name" ] || { echo "verify: the tag $tag has no pkgs/NAME/pkg.toml" >&2; exit 64; }
git -C "$root" show "$tag:pkgs/$name/pkg.toml" > "$dir/pkg.toml"
hosts=$(helper pkg "$dir/pkg.toml" hosts)

# The list of the assets: the release, then each page of its assets.
# shellcheck disable=SC2317 # retry runs api.
api() {
    case $1 in *\?*) a_q='&' ;; *) a_q='?' ;; esac
    if [ -n "${GH_TOKEN:-}" ] && command -v gh > /dev/null 2>&1; then
        gh api "$1" > "$2" && return 0
    fi
    a_n=$(od -An -N2 -tu2 /dev/urandom | tr -d ' ')
    curl -qfsSL --max-time 60 -o "$2" "https://forge.web.pkgforge.dev/github/$1${a_q}n=$a_n" && return 0
    curl -qfsSL --max-time 60 -o "$2" "https://api.github.com/$1"
}
json_get() { python3 -I -c 'import json, sys; d = json.load(open(sys.argv[1])); print(len(d) if sys.argv[2] == "len" else d[sys.argv[2]])' "$1" "$2"; }
retry api "repos/$repo/releases/tags/$tag" "$dir/api/release.json" || net "cannot read the release $tag of $repo"
id=$(json_get "$dir/api/release.json" id)
p=1
while :; do
    retry api "repos/$repo/releases/$id/assets?per_page=100&page=$p" "$dir/api/assets-$p.json" ||
        net "cannot read page $p of the assets of $tag"
    [ "$(json_get "$dir/api/assets-$p.json" len)" -eq 100 ] || break
    p=$((p + 1))
done
helper assets "$dir"/api/assets-*.json > "$dir/assets.tsv"
total=$(wc -l < "$dir/assets.tsv")
echo "verify: $tag ($name $release): $total assets, into $dir"

# The downloads: 8 at a time, then each missing file again, one by one.
url() { echo "https://github.com/$repo/releases/download/$tag/$1" | sed 's/+/%2B/g'; }
: > "$dir/curl.cfg"
while IFS=$tab read -r n _ _; do
    case $n in
        .* | *[!A-Za-z0-9._+-]*) add release sums fail "the asset name $n has a character outside A-Za-z0-9._+-"; continue ;;
    esac
    printf 'url = "%s"\noutput = "%s"\n' "$(url "$n")" "$dir/assets/$n" >> "$dir/curl.cfg"
done < "$dir/assets.tsv"
curl -q --parallel --parallel-max 8 -fsSL --retry 5 --retry-delay 3 --max-time 1800 -K "$dir/curl.cfg" || true
while IFS=$tab read -r n _ _; do
    case $n in .* | *[!A-Za-z0-9._+-]*) continue ;; esac
    [ ! -f "$dir/assets/$n" ] || continue
    retry curl -qfsSL --max-time 1800 -o "$dir/assets/$n" "$(url "$n")" || net "cannot download $n"
done < "$dir/assets.tsv"
helper sums "$dir/assets" "$dir/assets.tsv" >> "$res"

# The tools of podcrates, at the pins of release.yml.
pin() { sed -n "s/^  $1: *//p" "$root/.github/workflows/release.yml" | head -n1; }
PODCRATES_TAG=$(pin PODCRATES_TAG) CHECK_STATIC_SHA256=$(pin CHECK_STATIC_SHA256)
POD_RELEASE_SHA256=$(pin POD_RELEASE_SHA256)
export PODCRATES_TAG CHECK_STATIC_SHA256 POD_RELEASE_SHA256
cs=$dir/tools/check-static.sh
sh "$root/scripts/podcrates.sh" check-static "$cs" > "$dir/tools.log" 2>&1 || net "cannot get check-static.sh (tools.log)"
pr=$dir/tools/pod-release
if ! sh "$root/scripts/podcrates.sh" pod-release "$pr" >> "$dir/tools.log" 2>&1; then
    pr=
    [ "$(uname -m)" != x86_64 ] || net "cannot get pod-release (tools.log)"
fi

# The bundle and the index (pod-release of podcrates; release.yml runs
# it the same way on the run on the tag).
att=
for f in "$dir"/assets/*.attestation.jsonl; do
    [ ! -f "$f" ] || att=$(basename "$f")
done
note=${att:+; the release has $att}
if [ ! -f "$dir/assets/SHA256SUMS.sigstore.json" ]; then
    add release bundle absent "no SHA256SUMS.sigstore.json$note"
elif [ -z "$pr" ]; then
    add release bundle fail "no pod-release for $(uname -m): the bundle is not verified"
elif "$pr" verify --repo "$repo" --tag "$tag" --all "$dir/assets" > "$dir/bundle.log" 2>&1; then
    add release bundle pass "pod-release verify --all"
else
    add release bundle fail "pod-release verify --all: $(tail -n1 "$dir/bundle.log")"
fi
if [ ! -f "$dir/assets/release-index.json" ]; then
    add release index absent "no release-index.json$note"
elif [ -z "$pr" ]; then
    add release index fail "no pod-release for $(uname -m): the index is not verified"
elif "$pr" sums --all "$dir/assets" > "$dir/index.log" 2>&1; then
    add release index pass "pod-release sums --all"
else
    add release index fail "pod-release sums --all: $(tail -n1 "$dir/index.log")"
fi

# Each archive, unpacked into x/ARCHIVE. Each ELF file of it and each
# bare asset goes to check-static.sh.
is_elf() { [ "$(od -An -tx1 -N4 "$1" | tr -d ' \n')" = 7f454c46 ]; }
for f in "$dir"/assets/*-linux-*.tar.gz; do
    [ -f "$f" ] || continue
    a=$(basename "$f")
    h=${a##*-linux-}
    h=${h%.tar.gz}
    case " $(echo "$hosts" | tr '\n' ' ') " in *" $h "*) ;; *) add "$h" static fail "$a: $h is not a host of pkg.toml at $tag" ;; esac
    mkdir "$dir/x/$a"
    tar -xzf "$f" -C "$dir/x/$a" --no-same-owner 2> "$dir/tar.err" || add "$h" static fail "$a does not unpack: $(head -n1 "$dir/tar.err")"
    find "$dir/x/$a" -type f | sort | while IFS= read -r e; do
        if is_elf "$e"; then echo "$e"; fi
    done > "$dir/x/$a.elf"
done
for h in $hosts; do
    case $h in windows-*)
        # A Windows pseudo-host (T-033): its zip holds the programs.
        n=0
        for z in "$dir"/assets/*-"$release"-"$h".zip; do
            [ -f "$z" ] || continue
            mkdir "$dir/x/${z##*/}"
            python3 -I -m zipfile -e "$z" "$dir/x/${z##*/}" && n=$((n + 1))
        done
        find "$dir/x" -path "*-$release-$h.zip/*" -name '*.exe' -type f | sort > "$dir/pe-$h.txt"
        if [ "$n" = 0 ] || [ ! -s "$dir/pe-$h.txt" ]; then
            add "$h" static fail "no zip NAME-$release-$h.zip with a .exe file"
        elif tr '\n' '\0' < "$dir/pe-$h.txt" | xargs -0 python3 -I "$root/scripts/check-pe.py" > "$dir/pe-$h.log" 2>&1; then
            add "$h" static pass "$(wc -l < "$dir/pe-$h.txt") PE files of $h (scripts/check-pe.py)"
        else
            add "$h" static fail "scripts/check-pe.py: $(grep -m1 -v ': amd64, imports' "$dir/pe-$h.log")"
        fi
        # No ELF file: the check.sh of the host is untested (step 6).
        : > "$dir/elf-$h.txt"
        continue ;;
    esac
    m=$(python3 -I "$root/scripts/pkg.py" host "$h" bare)
    cat "$dir"/x/*-"$release"-linux-"$h".tar.gz.elf > "$dir/elf-$h.txt" 2> /dev/null || true
    for f in "$dir"/assets/*-"$m"-Linux-*; do
        if [ -f "$f" ] && is_elf "$f"; then echo "$f" >> "$dir/elf-$h.txt"; fi
    done
    ls "$dir"/assets/*-"$release"-linux-"$h".tar.gz > /dev/null 2>&1 || add "$h" static fail "no archive NAME-$release-linux-$h.tar.gz"
    # Only an ELF file of the machine of the host is a program of the
    # host; the others (the firmware of a guest) are counted.
    helper elf-host "$h" "$dir/elf-$h.txt" "$dir/other-$h.txt" > "$dir/host-$h.txt"
    mv "$dir/host-$h.txt" "$dir/elf-$h.txt"
    o=$(wc -l < "$dir/other-$h.txt")
    n=0 bad=0
    while IFS= read -r e; do
        n=$((n + 1))
        if ! sh "$cs" "$e" > /dev/null 2> "$dir/static.err"; then
            add "$h" static fail "${e#"$dir"/} is not static: $(head -n1 "$dir/static.err")"
            bad=$((bad + 1))
        fi
    done < "$dir/elf-$h.txt"
    if [ "$n" = 0 ]; then
        add "$h" static fail "no ELF file in the archives and the bare assets of $h"
    elif [ "$bad" = 0 ]; then
        add "$h" static pass "$n ELF files of $h, $o ELF files of another machine"
    fi
done
helper bare "$dir/assets" "$dir/x" "$dir/pkg.toml" "$release" >> "$res"

# The check.sh of the tag for each host.
if [ -n "$run_checks" ]; then
    mkdir "$dir/recipe"
    git -C "$root" archive "$tag" | tar -xf - -C "$dir/recipe"
    check=$(helper pkg "$dir/pkg.toml" build.check)
    for h in $hosts; do
        if [ -n "$check_hosts" ]; then
            case " $check_hosts " in *" $h "*) ;; *) add "$h" check untested "not in --check-hosts"; continue ;; esac
        fi
        # The kernel runs an ELF program of the host natively, or by
        # qemu-user in binfmt_misc (scripts/verify_release.py runnable).
        e=$( (grep '/bin/' "$dir/elf-$h.txt" || cat "$dir/elf-$h.txt") | head -n1)
        if [ -z "$e" ] || ! helper runnable "$e"; then
            add "$h" check untested "this machine cannot run a program of $h (binfmt_misc: scripts/binfmt.sh)"
            continue
        fi
        # dist/ holds the files of the host, source/ the source assets,
        # as in the output of scripts/build.sh.
        w=$dir/run/$h
        mkdir -p "$w/dist" "$w/source"
        # A source asset can hold -linux- in its name (util-linux-2.42.4.tar.xz):
        # scripts/guest_check.py classify.
        ls "$dir/assets" > "$dir/names.txt"
        python3 -I "$root/scripts/guest_check.py" classify "$dir/names.txt" "$release" "$h" > "$dir/files-$h.txt"
        while read -r k b; do
            case $k in dist | source) ln -s "$dir/assets/$b" "$w/$k/$b" ;; esac
        done < "$dir/files-$h.txt"
        echo "verify: check.sh of $tag on $h"
        rc=0
        (cd "$w" && ARCH=$h PACKAGE=$name RELEASE=$release CHECK_STATIC=$cs \
            timeout "${VERIFY_CHECK_TIMEOUT:-3600}" sh "$dir/recipe/pkgs/$name/$check" "$w/dist" "$release" "$h") \
            > "$dir/check-$h.log" 2>&1 < /dev/null || rc=$?
        helper checklog "$h" "$dir/check-$h.log" "$rc" >> "$res"
    done
else
    for h in $hosts; do add "$h" check untested "no --run-checks"; done
fi

# A package with moved-to (T-018) makes no new release here: a fault of
# its bundle, index or bare assets is frozen, not a fault.
cur=$root/pkgs/$name/pkg.toml
moved=$(helper moved "$dir/pkg.toml" "$cur")
if [ -n "$moved" ]; then
    helper freeze "$res" "$moved" > "$res.new"
    mv "$res.new" "$res"
fi

echo "verify: $tag"
rc=0
helper matrix "$res" || rc=$?
[ "$rc" -le 1 ] || exit 64
exit "$rc"
