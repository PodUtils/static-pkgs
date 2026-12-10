#!/bin/sh
# Put the outputs of each host of a build into the assets of one release.
#
#   sh scripts/assemble.sh NAME RELEASE INDIR OUTDIR NOTES
#
# INDIR holds one directory out-ARCH for each host of pkgs/NAME/pkg.toml,
# each with dist/ and source/ (scripts/build.sh). OUTDIR gets each file of
# each dist/ (NAME-RELEASE-linux-ARCH.*; for a Windows pseudo-host
# windows-amd64, NAME-RELEASE-windows-amd64.* and -windows-amd64-*, with
# no bare asset), each ./bin/NAME of each archive (not a symbolic link, not a
# script) as the bare asset NAME-ARCH-Linux-SET (ARCH as uname -m; SET
# is `set` of pkg.toml, default full), the files of source/ (the same bytes on each host, else exit 1),
# and SHA256SUMS of them all. NOTES gets the body of the release.
# It fails when a source asset of `scripts/pkg.py sources` is missing, when
# a source file is not one of them, and when a file of a static link
# (NAME-RELEASE-linux-ARCH.linked.txt) has a copyleft licence and no source
# asset (`scripts/pkg.py linked`).
# COMMIT (the commit of this repository) and REPO (OWNER/NAME) go into the
# notes and the index; GITHUB_SHA and GITHUB_REPOSITORY are their defaults.
# With RELEASE_INDEX, OUTDIR also gets release-index.json.
set -eu
[ "$#" -eq 5 ] || { echo "usage: assemble.sh NAME RELEASE INDIR OUTDIR NOTES" >&2; exit 2; }
name=$1 release=$2 in=$3 out=$4 notes=$5
root=$(cd "$(dirname "$0")/.." && pwd)
pkgdir=$root/pkgs/$name
commit=${COMMIT:-${GITHUB_SHA:-}}
repo=${REPO:-${GITHUB_REPOSITORY:-PodUtils/static-pkgs}}
[ -n "$commit" ] || commit=$(git -C "$root" rev-parse HEAD)
pkg() { python3 -I "$root/scripts/pkg.py" "$@"; }
die() { echo "assemble: $*" >&2; exit 1; }

tag=$(pkg release "$pkgdir" "$release")
hosts=$(pkg get "$pkgdir" hosts)
mkdir -p "$out"
[ -z "$(find "$out" -mindepth 1 -maxdepth 1)" ] || die "$out is not empty"
first=
for h in $hosts; do
    d=$in/out-$h
    if [ ! -d "$d/dist" ] || [ ! -d "$d/source" ]; then die "no build of $h in $d"; fi
    for f in "$d"/dist/*; do
        b=$(basename "$f")
        case $h:$b in
            windows-*:*-"$h".* | windows-*:*-"$h"-*) ;;
            windows-*:*) die "$f does not name the host $h" ;;
            *:*-linux-"$h".*) ;;
            *) die "$f does not name the host $h" ;;
        esac
        [ ! -e "$out/$b" ] || die "two files $b"
        cp "$f" "$out/$b"
    done
    if [ -z "$first" ]; then
        first=$h
        cp "$d"/source/* "$out/"
    else
        a=$(cd "$in/out-$first/source" && sha256sum -- *)
        b=$(cd "$d/source" && sha256sum -- *)
        [ "$a" = "$b" ] || die "the source of $h is not the source of $first: $(echo; echo "$a"; echo "$b")"
    fi
done
# The bare binaries (the owner, 2026-12-03): each ./bin/NAME of each
# archive of each host as the asset NAME-ARCH-Linux-SET, ARCH as uname -m.
set_name=$(pkg get "$pkgdir" set 2> /dev/null || echo full)
# bare of pkg.toml: the patterns of the programs with a bare asset (default
# each one); bare-note says where the others are.
bare_pats=$(pkg get "$pkgdir" bare 2> /dev/null || echo '*')
bare_note=$(pkg get "$pkgdir" bare-note 2> /dev/null || true)
bare_ok() {
    # No expansion of a pattern to the names of files.
    set -f
    for b_p in $bare_pats; do
        # shellcheck disable=SC2254 # b_p is a pattern of pkg.toml.
        case $1 in $b_p) set +f; return 0 ;; esac
    done
    set +f
    return 1
}
bare=$(mktemp -d)
for h in $hosts; do
    m=$(python3 -I "$root/scripts/pkg.py" host "$h" bare)
    for a in "$out"/*-"$release"-linux-"$h".tar.gz; do
        [ -f "$a" ] || continue
        rm -rf "$bare/x" && mkdir "$bare/x"
        tar -xzf "$a" -C "$bare/x" --no-same-owner
        [ -d "$bare/x/bin" ] || continue
        # A symbolic link (unxz to xz, ls to coreutils) gives no bare asset:
        # its target has one, and a multi-call binary takes its command from
        # argv[0] (a link of the user). Each bare asset is one call of the API
        # of GitHub: coreutils for nine hosts would need about 1000.
        for f in "$bare/x/bin"/*; do
            t=$(readlink -f "$f")
            case $t in "$bare/x"/*) ;; *) die "./bin/$(basename "$f") of $(basename "$a") leaves the archive" ;; esac
            [ -f "$t" ] || continue
            [ ! -L "$f" ] || continue
            # A script (#!, pkgs/NAME/scripts.txt) is not a binary: it
            # needs its interpreter (T-022). It stays in the archive.
            [ "$(head -c 2 "$t")" != '#!' ] || continue
            # A name with a character other than A-Z a-z 0-9 . _ - (the [
            # of coreutils, the c++filt of binutils) gets no bare asset: gh
            # release create reads each name as a glob pattern, and GitHub
            # changes + to . (binutils-2.47.1, run 47461926223). The program
            # stays in the archive.
            case $(basename "$f") in *[!A-Za-z0-9._-]*) continue ;; esac
            bare_ok "$(basename "$f")" || continue
            b=$(basename "$f")-$m-Linux-$set_name
            [ ! -e "$out/$b" ] || die "two archives give the bare asset $b"
            cp "$t" "$out/$b"
            cmp -s "$t" "$out/$b" || die "$b is not ./bin/$(basename "$f") of $(basename "$a")"
        done
    done
done
rm -rf "$bare"
pkg sources "$pkgdir" > "$out/.sources"
while IFS="$(printf '\t')" read -r part asset; do
    [ -f "$out/$asset" ] || die "no source asset $asset of $part"
done < "$out/.sources"
for f in "$in/out-$first"/source/*; do
    b=$(basename "$f")
    cut -f 2 "$out/.sources" | grep -qxF "$b" || die "the source file $b is not a source asset of pkg.toml"
done
n=0
for f in "$out"/*.linked.txt; do
    [ -f "$f" ] || continue
    pkg linked "$pkgdir" "$f" "$out"
    n=$((n + 1))
done
[ "$n" -gt 0 ] || die "no list of the static link (*.linked.txt)"
mv "$out/.sources" "$out.sources"
# release-index.json (release-index.v1 of podcrates) of each file, before
# SHA256SUMS: the signature of SHA256SUMS signs the index too. The date is
# the time of the commit. RELEASE_INDEX: the path of release-index.py
# (scripts/podcrates.sh release-index); with no value, no index.
if [ -n "${RELEASE_INDEX:-}" ]; then
    date=$(git -C "$root" log -1 --format=%ct "$commit" 2> /dev/null || echo 0)
    (cd "$out" && python3 -I "$RELEASE_INDEX" --project "$repo" --version "$tag" --dir . \
        --date "$date" --commit "$commit" --out release-index.json -- *)
    echo "assemble: release-index.json of $tag"
fi
(cd "$out" && sha256sum -- * > "$out/SHA256SUMS.new" && mv "$out/SHA256SUMS.new" "$out/SHA256SUMS")
cat "$out/SHA256SUMS"
# A release of GitHub holds at most 1000 assets: the upload of asset 1001
# gives HTTP 422 (util-linux-2.42.4.2, run 47351804534). The job publish
# also adds SHA256SUMS.sigstore.json.
set -- "$out"/*
for f; do
    case $(basename "$f") in *[!A-Za-z0-9._-]*) die "$(basename "$f"): GitHub changes a character of this name" ;; esac
done
[ "$(($# + 1))" -le 1000 ] || die "$(($# + 1)) assets: a release of GitHub holds at most 1000"

summary=$(pkg get "$pkgdir" summary)
licence=$(pkg get "$pkgdir" licence)
note=$(pkg get "$pkgdir" licence-note 2>/dev/null || true)
{
    echo "$summary."
    echo
    # A tarball with no git source has no tag and no commit. A tarball with
    # no source.signer is pinned by its SHA-256 only (T-037).
    if pkg get "$pkgdir" source.commit > /dev/null 2>&1; then
        echo "- Upstream: $(pkg get "$pkgdir" source.repo) $(pkg get "$pkgdir" source.ref), commit \`$(pkg get "$pkgdir" source.commit)\`."
    fi
    if pkg get "$pkgdir" source.tarball > /dev/null 2>&1; then
        tarball_line="- Release tarball: $(pkg get "$pkgdir" source.tarball), SHA-256 \`$(pkg get "$pkgdir" source.tarball-sha256)\`"
        if pkg get "$pkgdir" source.sums > /dev/null 2>&1; then
            tarball_line="$tarball_line, in $(pkg get "$pkgdir" source.sums)"
        fi
        if pkg get "$pkgdir" source.signer > /dev/null 2>&1; then
            tarball_line="$tarball_line, signed by \`$(pkg get "$pkgdir" source.signer)\`."
        else
            tarball_line="$tarball_line, pinned by its SHA-256."
        fi
        echo "$tarball_line"
    fi
    python3 -I - "$pkgdir/pkg.toml" <<'EOF'
import sys
import tomllib

with open(sys.argv[1], "rb") as f:
    p = tomllib.load(f)
for d in p.get("dep", []):
    if "tarball" in d:
        where = f"{d['tarball']}, SHA-256 `{d['tarball-sha256']}`"
    else:
        where = f"{d['repo']} {d['ref']}, commit `{d['commit']}`"
    print(f"- Part: {d['name']} {d['version']} ({d['licence']}), {where}.")
EOF
    echo "- Build image: \`$(pkg get "$pkgdir" build.image)\`."
    echo "- Recipe: https://github.com/$repo/tree/$commit/pkgs/$name"
    echo "- Licence: $licence. ${note}"
    echo
    echo "The source of each part (the files \`*.tar.*\` and \`*.sig\` of this release):"
    echo
    while IFS="$(printf '\t')" read -r part asset; do
        echo "- $part: \`$asset\`"
    done < "$out.sources"
    echo
    if [ -f "$pkgdir/scripts.txt" ]; then
        echo "Each script of the archives needs its interpreter on the host (\`scripts.txt\` of the recipe, T-022). It has no bare asset:"
        echo
        grep -v -e '^#' -e '^[[:space:]]*$' "$pkgdir/scripts.txt" | while read -r s_p s_i s_r; do
            echo "- \`$s_p\` (\`$s_i\`): $s_r"
        done
        echo
    fi
    echo "The files \`*.linked.txt\` give each input file of the static link, its owner, its licence and its source asset."
    echo
    echo "Each binary is also a bare asset \`NAME-ARCH-Linux-$set_name\` (\`ARCH\` as \`uname -m\`): the same bytes as \`./bin/NAME\` of its archive. Download it, check it with \`SHA256SUMS\`, and run it with no archive tool. A tool that is a symbolic link to a multi-call binary (\`ls\` to \`coreutils\`) has no bare asset: make the link to the bare binary, with the name of the tool. A program with a character other than \`A-Z a-z 0-9 . _ -\` in its name (\`c++filt\`) has no bare asset: it is in the archive only."
    for h in $hosts; do
        case $h in windows-*) echo; echo "The files \`$tag-$h.*\` and \`$tag-$h-*\` are the programs of $h. They have no bare asset." ;; esac
    done
    if [ -n "$bare_note" ]; then
        echo
        echo "Only the programs that match \`$(echo "$bare_pats" | tr '\n' ' ' | sed 's/ $//')\` have a bare asset in this release. $bare_note"
    fi
    echo
    echo "Each file and its SHA-256:"
    echo
    echo '```'
    cat "$out/SHA256SUMS"
    echo '```'
    echo
    echo "Check the signature of SHA256SUMS (the keyless signature of \`release.yml\` at the tag), then each file:"
    echo
    echo '```sh'
    echo "cosign verify-blob --bundle SHA256SUMS.sigstore.json \\"
    echo "  --certificate-identity https://github.com/$repo/.github/workflows/release.yml@refs/tags/$tag \\"
    echo "  --certificate-oidc-issuer https://token.actions.githubusercontent.com SHA256SUMS"
    echo "sha256sum -c --ignore-missing SHA256SUMS"
    echo '```'
    if [ -f "$out/release-index.json" ]; then
        echo
        echo "Or with \`pod-release\` of PodUtils/podcrates (the signature, each file in the directory and \`release-index.json\`):"
        echo
        echo '```sh'
        echo "pod-release verify --repo $repo --tag $tag DIR"
        echo '```'
    fi
    echo
    echo "Release: \`$tag\`."
} > "$notes"
rm -f "$out.sources"
