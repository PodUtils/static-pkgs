#!/bin/sh
# SPDX-License-Identifier: 0BSD
# Run native test binaries from build.sh. Keep them out of the release.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
fixtures=$(cd "$1" && pwd)
image=$(python3 -I "$here/../../scripts/pkg.py" get "$here" build.image)
run_fixture() {
    docker run --rm --network none --cap-drop ALL --read-only --user 12345:12345 \
        --security-opt no-new-privileges --tmpfs /tmp:rw,nosuid,nodev,mode=1777 \
        -e USER=agent12345 -e HOME=/tmp/home -e SHELL=/bin/sh \
        -v "$fixtures:/fixtures:ro" "$image" /bin/sh -ec \
        'mkdir -m 700 "$HOME"; exec "$@"' sh "$@" > "$log" 2>&1 || { cat "$log"; exit 1; }
    cat "$log"
}
check_fixture() {
    testname=$1
    shift
    run_fixture "$@"
    grep -q "^--- PASS: $testname " "$log" || { echo "no passing $testname" >&2; exit 1; }
}
log=$(mktemp)
trap 'rm -f "$log"' EXIT
check_fixture TestRelayPatchP21Login /fixtures/tailssh.test -test.run='^TestRelayPatchP21Login$' -test.v -test.timeout=60s
for mode in unix route both; do
    echo "check: socket denial $mode"
    check_fixture TestRelayPatchP24Browser /fixtures/restrict "$mode"
    grep -q "^--- PASS: TestRelayPatchP28Transfer " "$log" || { echo "peer transfer failed or skipped" >&2; exit 1; }
    grep -q '^--- PASS: TestRelayPatchP30Trial ' "$log" || { echo "trial failed or skipped" >&2; exit 1; }
    grep -q '^--- PASS: TestRelayPatchP31DeviceApproval ' "$log" || { echo "device approval failed or skipped" >&2; exit 1; }
done
echo "check: stop each session and trial after one proxy denial"
run_fixture /fixtures/check-profile
