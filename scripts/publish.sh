#!/bin/sh
# The GitHub release of a tag from the files of a directory (the job
# publish of release.yml), and a retry for a call of the API of GitHub.
#
#   sh scripts/publish.sh release TAG DIR NOTES
#   sh scripts/publish.sh retry COMMAND...
#
# release: make the draft of TAG with each file of DIR and the body NOTES,
# then publish it. A draft of TAG that a failed run left keeps each asset
# with the SHA-256 of its file; the run uploads the other files again, so
# that a rerun finishes it. A published release of TAG is never changed:
# exit 1.
# Each file costs one call of the API (a POST to uploads.github.com); a
# failed POST falls back to gh release upload --clobber.
# retry: run the command again after a failure (the API limit of
# github.token: HTTP 403), with a wait of 2, 4, 8, ... minutes, for at most
# 70 minutes in all. A release with more assets than the limit of one
# hour takes more than one hour: the job publish has 360 minutes.
# GH_TOKEN and GITHUB_REPOSITORY come from the workflow.
set -eu
die() { echo "publish: $*" >&2; exit 1; }
: "${GITHUB_REPOSITORY:?}"

retry() {
    r_wait=120 r_all=0
    until "$@"; do
        [ "$r_all" -lt 4200 ] || die "failed for 70 minutes: $*"
        echo "publish: failed, a new try in $r_wait s: $*" >&2
        sleep "$r_wait"
        r_all=$((r_all + r_wait))
        [ "$r_wait" -ge 960 ] || r_wait=$((r_wait * 2))
    done
}

# release_of TAG: "ID DRAFT" of the release of TAG, or nothing. It reads each
# page of the list (a draft has no URL of its tag).
release_of() {
    f_page=1
    while :; do
        f_out=$(retry gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100&page=$f_page" \
            --jq "length, (.[] | select(.tag_name == \"$1\") | \"\(.id) \(.draft)\")")
        f_n=$(echo "$f_out" | sed -n 1p)
        f_hit=$(echo "$f_out" | sed -n 2p)
        [ -z "$f_hit" ] || { echo "$f_hit"; return 0; }
        [ "$f_n" -eq 100 ] || return 0
        f_page=$((f_page + 1))
    done
}

# assets ID: "NAME DIGEST ASSET-ID" for each asset of the release ID.
assets() {
    a_page=1
    while :; do
        a_out=$(retry gh api "repos/$GITHUB_REPOSITORY/releases/$1/assets?per_page=100&page=$a_page" \
            --jq '.[] | "\(.name) \(.digest) \(.id)"')
        [ -z "$a_out" ] || echo "$a_out"
        [ "$(echo "$a_out" | grep -c .)" -eq 100 ] || return 0
        a_page=$((a_page + 1))
    done
}

# post ID FILE: one call that uploads FILE.
post() {
    gh api --method POST -H "Content-Type: application/octet-stream" --input "$2" \
        "https://uploads.github.com/repos/$GITHUB_REPOSITORY/releases/$1/assets?name=$2" \
        --jq .name > /dev/null
}

# same ID: each asset of the release ID is a file of this directory with
# the same SHA-256, and each file is an asset.
same() {
    s_list=$(assets "$1")
    echo "$s_list" | awk '{ print substr($2, 8) "  " $1 }' | sha256sum -c --quiet - || return 1
    set -- *
    [ "$(echo "$s_list" | grep -c .)" -eq "$#" ] || { echo "publish: other assets" >&2; return 1; }
}

case ${1:-} in
    retry)
        shift
        retry "$@"
        ;;
    release)
        [ "$#" -eq 4 ] || die "usage: publish.sh release TAG DIR NOTES"
        tag=$2 dir=$3 notes=$4
        rel=$(release_of "$tag")
        top=$(pwd)
        cd "$dir"
        case ${rel#* } in
            "")
                # A draft first: the release shows only when each file is in it.
                # The POST gives the ID: the list of releases can show a new
                # draft some seconds later (run 47336010667).
                git -C "$top" rev-parse -q --verify "refs/tags/$tag" > /dev/null || die "no tag $tag"
                rel="$(retry gh api --method POST "repos/$GITHUB_REPOSITORY/releases" \
                    -f tag_name="$tag" -f name="$tag" -F draft=true -F body=@"$notes" \
                    --jq .id) true"
                ;;
            true) echo "publish: the draft of $tag exists: it keeps each asset with the same SHA-256" ;;
            *) die "the release $tag is published: it does not change" ;;
        esac
        id=${rel% *}
        [ "${rel#* }" = true ] || die "no draft of $tag"
        retry gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --notes-file "$notes"
        have=$(mktemp)
        assets "$id" > "$have"
        kept=0 sent=0
        # One file for each call: a failed call loses one file, not the rest.
        for f in *; do
            case $f in *[!A-Za-z0-9._+-]*) die "a name of an asset with a bad character: $f" ;; esac
            sum=$(sha256sum -- "$f" | cut -d' ' -f1)
            old=$(awk -v n="$f" '$1 == n' "$have")
            if [ "$(echo "$old" | cut -d' ' -f2)" = "sha256:$sum" ]; then
                kept=$((kept + 1))
                continue
            fi
            [ -z "$old" ] || retry gh api --method DELETE \
                "repos/$GITHUB_REPOSITORY/releases/assets/$(echo "$old" | cut -d' ' -f3)"
            post "$id" "$f" ||
                retry gh release upload "$tag" --repo "$GITHUB_REPOSITORY" --clobber -- "$f"
            sent=$((sent + 1))
        done
        rm -f "$have"
        echo "publish: $sent files sent, $kept assets kept"
        # Each file of DIR must be an asset with its SHA-256, and no other.
        retry same "$id"
        retry gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --draft=false
        retry gh release view "$tag" --repo "$GITHUB_REPOSITORY" --json assets \
            --jq '.assets[] | "\(.name) \(.size) \(.digest)"'
        ;;
    *) die "usage: publish.sh release TAG DIR NOTES | retry COMMAND..." ;;
esac
