#!/bin/sh
# The GitHub release of a tag from the files of a directory (the job
# publish of release.yml), and a retry for a call of the API of GitHub.
#
#   sh scripts/publish.sh release TAG DIR NOTES
#   sh scripts/publish.sh retry COMMAND...
#
# release: make the draft of TAG with each file of DIR and the body NOTES,
# then publish it. A draft of TAG that a failed run left takes the files
# again (--clobber), so that a rerun finishes it. A published release of
# TAG is never changed: exit 1.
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

case ${1:-} in
    retry)
        shift
        retry "$@"
        ;;
    release)
        [ "$#" -eq 4 ] || die "usage: publish.sh release TAG DIR NOTES"
        tag=$2 dir=$3 notes=$4
        state=$(retry gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" \
            --jq "[.[] | select(.tag_name == \"$tag\") | .draft] | first // \"none\"")
        cd "$dir"
        case $state in
            none)
                # A draft first: the release shows only when each file is in it.
                retry gh release create "$tag" --repo "$GITHUB_REPOSITORY" --verify-tag --draft \
                    --title "$tag" --notes-file "$notes"
                ;;
            true) echo "publish: the draft of $tag exists: it takes the files again" ;;
            *) die "the release $tag is published: it does not change" ;;
        esac
        retry gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --notes-file "$notes"
        # One file for each call: a failed call loses one file, not the rest.
        for f in *; do
            retry gh release upload "$tag" --repo "$GITHUB_REPOSITORY" --clobber -- "$f"
        done
        retry gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --draft=false
        retry gh release view "$tag" --repo "$GITHUB_REPOSITORY" --json assets \
            --jq '.assets[] | "\(.name) \(.size) \(.digest)"'
        ;;
    *) die "usage: publish.sh release TAG DIR NOTES | retry COMMAND..." ;;
esac
