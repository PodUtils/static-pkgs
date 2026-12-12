# SPDX-License-Identifier: 0BSD
# Read the full "go test -v" log. Print package names, test names and
# source locations only. A diagnostic can contain a private URL.
function report() {
    if (test != "") print "failed test", test, location
}
$1 == "===" && $2 == "RUN" {
    test = $3
    sub(/\/.*/, "", test)
    if (test !~ /^TestRelayPatch[A-Za-z0-9_]+$/) test = ""
    location = ""
}
$1 ~ /^[a-zA-Z0-9_]+_test[.]go:[0-9]+:$/ { location = $1 }
$1 == "---" && $2 == "FAIL:" { report() }
$1 == "panic:" || $1 == "fatal" { report() }
$1 == "FAIL" && $2 ~ /^tailscale[.]com\/[a-zA-Z0-9_\/-]+$/ {
    print "failed package", $2
    test = ""
}
$1 ~ /^[.\/a-zA-Z0-9_-]+[.]go:[0-9]+:[0-9]+:$/ { print "source", $1 }
