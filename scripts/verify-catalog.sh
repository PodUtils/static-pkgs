#!/bin/sh
# Verify each current release of the catalog (T-021): the release of each
# tool of catalog/tools.toml with state = "published"
# (scripts/catalog.py list published).
#
#   sh scripts/verify-catalog.sh [--keep] [--run-checks] [--check-hosts H,...] [DIR]
#
# DIR (a new or empty directory; default a new directory of mktemp) gets
# one directory TAG for each release (scripts/verify-release.sh TAG
# DIR/TAG, with the options), TAG.log (its output), summary.txt (one line
# TAG STATE FAULTS FROZEN for each release) and faults.txt (each fault, with its
# tag). STATE is pass, frozen (no fault, but a frozen result of a package
# with moved-to, T-018), fault, network or usage. With no --keep, the
# command removes the assets and the unpacked files of each release after
# its verify, and keeps results.tsv and the logs.
# VERIFY_TAGS: verify only these tags (words), not the catalog.
#
# Exit 0: no fault. 1: a release has a fault. 64: a usage error. 69: no
# fault, but the network failed for a release.
set -eu
usage() {
    echo "usage: verify-catalog.sh [--keep] [--run-checks] [--check-hosts H,...] [DIR]" >&2
    exit 64
}
opts='' keep=''
while [ "$#" -gt 0 ]; do
    case $1 in
        --keep) keep=1; shift ;;
        --run-checks) opts="$opts --run-checks"; shift ;;
        --check-hosts) [ "$#" -ge 2 ] || usage; opts="$opts --check-hosts $2"; shift 2 ;;
        -*) usage ;;
        *) break ;;
    esac
done
[ "$#" -le 1 ] || usage
case $opts in *[!A-Za-z0-9,\ -]*) usage ;; esac
root=$(cd "$(dirname "$0")/.." && pwd)
if [ -n "${1:-}" ]; then dir=$1; else dir=$(mktemp -d "${TMPDIR:-/tmp}/verify-catalog.XXXXXX"); fi
mkdir -p "$dir"
[ -z "$(ls -A "$dir")" ] || { echo "verify-catalog: $dir is not empty" >&2; exit 64; }
dir=$(cd "$dir" && pwd)
if [ -n "${VERIFY_TAGS:-}" ]; then
    tags=$VERIFY_TAGS
else
    tags=$(python3 -I "$root/scripts/catalog.py" list published | cut -f 4 | sort -u)
fi
[ -n "$tags" ] || { echo "verify-catalog: no published release" >&2; exit 64; }
: > "$dir/summary.txt"
: > "$dir/faults.txt"
n=0 bad=0 lost=0
for t in $tags; do
    n=$((n + 1))
    rc=0
    # shellcheck disable=SC2086 # opts: one word for each option.
    sh "$root/scripts/verify-release.sh" $opts "$t" "$dir/$t" > "$dir/$t.log" 2>&1 || rc=$?
    f=0
    if [ -f "$dir/$t/results.tsv" ]; then
        f=$(awk -F '\t' '$3 == "fail" || $3 == "absent"' "$dir/$t/results.tsv" | wc -l)
        awk -F '\t' -v t="$t" '$3 == "fail" || $3 == "absent" { print t " " $1 " " $2 " " $3 ": " $4 }' \
            "$dir/$t/results.tsv" >> "$dir/faults.txt"
    fi
    z=0
    [ ! -f "$dir/$t/results.tsv" ] || z=$(awk -F '\t' '$3 == "frozen"' "$dir/$t/results.tsv" | wc -l)
    case $rc in
        0) s=pass; [ "$z" = 0 ] || s=frozen ;;
        1) s=fault; bad=$((bad + 1)) ;;
        69) s=network; lost=$((lost + 1)); echo "$t network: $(tail -n1 "$dir/$t.log")" >> "$dir/faults.txt" ;;
        *) s=usage; bad=$((bad + 1)); echo "$t usage: $(tail -n1 "$dir/$t.log")" >> "$dir/faults.txt" ;;
    esac
    printf '%s %s %s %s\n' "$t" "$s" "$f" "$z" | tee -a "$dir/summary.txt"
    [ -n "$keep" ] || rm -rf "$dir/$t/assets" "$dir/$t/x" "$dir/$t/run" "$dir/$t/recipe" "$dir/$t/tools"
done
echo "verify-catalog: $n releases, $bad with a fault, $lost with a network failure, in $dir"
cat "$dir/faults.txt"
[ "$bad" = 0 ] || exit 1
[ "$lost" = 0 ] || exit 69
