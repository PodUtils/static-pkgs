#!/bin/sh
# The tools of PodUtils/podcrates that release.yml uses, pinned.
#
#   sh scripts/podcrates.sh check-static FILE
#   sh scripts/podcrates.sh release-index FILE
#   sh scripts/podcrates.sh pod-release FILE
#   sh scripts/podcrates.sh assets-run RUN
#
# check-static and release-index: write scripts/check-static.sh or
# scripts/release-index.py of the tag PODCRATES_TAG to FILE, and check it
# against CHECK_STATIC_SHA256 or RELEASE_INDEX_SHA256.
# pod-release: build pod-release (crates/pod-release, the feature cli) from
# the tag PODCRATES_TAG, check that the tag is the commit PODCRATES_COMMIT,
# and copy the binary to FILE. Needs cargo.
# assets-run: check that the run RUN is a run of release.yml on main
# (workflow_dispatch) of the commit GITHUB_SHA, and that its jobs assemble
# and image passed. Needs gh with GH_TOKEN.
set -eu
die() { echo "podcrates: $*" >&2; exit 1; }
[ "$#" -eq 2 ] || die "usage: podcrates.sh check-static|release-index|pod-release|assets-run ARG"
: "${PODCRATES_TAG:?}"
retry() {
    n=1
    until "$@"; do
        [ "$n" -lt 5 ] || die "failed 5 times: $*"
        sleep $((n * 10))
        n=$((n + 1))
    done
}
case $1 in
    check-static | release-index)
        if [ "$1" = check-static ]; then sum=${CHECK_STATIC_SHA256:?}; else sum=${RELEASE_INDEX_SHA256:?}; fi
        f=$(echo "$1" | sed 's/-index$/-index.py/; s/^check-static$/check-static.sh/')
        retry curl -qfsSL --max-time 60 -o "$2" \
            "https://raw.githubusercontent.com/PodUtils/podcrates/$PODCRATES_TAG/scripts/$f"
        echo "$sum  $2" | sha256sum -c - || die "$f is not the pin"
        ;;
    pod-release)
        : "${PODCRATES_COMMIT:?}"
        src=$(mktemp -d)
        git init -q "$src"
        git -C "$src" remote add origin https://github.com/PodUtils/podcrates.git
        retry git -C "$src" fetch -q --depth=1 origin "refs/tags/$PODCRATES_TAG:refs/tags/$PODCRATES_TAG"
        got=$(git -C "$src" rev-parse "refs/tags/$PODCRATES_TAG^{commit}")
        [ "$got" = "$PODCRATES_COMMIT" ] || die "$PODCRATES_TAG is the commit $got, not $PODCRATES_COMMIT"
        git -C "$src" checkout -q "$PODCRATES_COMMIT"
        (cd "$src" && cargo build -q --locked --release -p pod-release --features cli)
        install -m 0755 "$src/target/release/pod-release" "$2"
        rm -rf "$src"
        "$2" --version
        ;;
    assets-run)
        : "${GITHUB_REPOSITORY:?}" "${GITHUB_SHA:?}"
        t=$(mktemp)
        gh api "repos/$GITHUB_REPOSITORY/actions/runs/$2" \
            --jq '[.path, .head_branch, .head_sha, .event] | @tsv' > "$t"
        cat "$t"
        IFS="$(printf '\t')" read -r path branch sha event < "$t"
        [ "$path" = .github/workflows/release.yml ] || die "run $2 is of $path"
        if [ "$branch" != main ] || [ "$event" != workflow_dispatch ]; then die "run $2 is not a run on main"; fi
        [ "$sha" = "$GITHUB_SHA" ] || die "run $2 built $sha, not the commit $GITHUB_SHA"
        gh api "repos/$GITHUB_REPOSITORY/actions/runs/$2/jobs" \
            --jq '.jobs[] | select(.name == "assemble" or .name == "image") | .conclusion' > "$t"
        [ "$(grep -c '^success$' "$t")" = 2 ] || die "assemble and image of run $2 did not pass"
        rm -f "$t"
        ;;
    *) die "no command $1" ;;
esac
