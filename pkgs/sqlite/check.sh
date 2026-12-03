#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of SQLite on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/sqlite/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/sqlite3, sqldiff and sqlite3_rsync, each a static
# ELF. Each program reports the version of pkg.toml. sqlite3 runs SQL with
# JSON, FTS5, RTREE and math functions, writes a database and an sqlar
# archive (zlib), and sqldiff compares two databases. sqlite3 reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members sqlite ./bin/sqlite3 ./bin/sqldiff ./bin/sqlite3_rsync
ck_static
b=$root/bin
ck_line "$version " "$b/sqlite3" --version
ck_line "$version " "$b/sqldiff" --version
ck_line "$version " "$b/sqlite3_rsync" --version
q() { "$b/sqlite3" "$@"; }
[ "$(q :memory: "select json_extract(json_object('a', 2), '\$.a') * 21")" = 42 ] || die "JSON fails"
[ "$(q :memory: "create virtual table t using fts5(x); insert into t values ('static tools'); select count(*) from t where t match 'tools'")" = 1 ] ||
    die "FTS5 fails"
[ "$(q :memory: "create virtual table r using rtree(id, a, b); insert into r values (1, 0, 5); select id from r where a <= 3 and b >= 3")" = 1 ] ||
    die "RTREE fails"
[ "$(q :memory: "select cast(sqrt(144) as int)")" = 12 ] || die "math fails"
q "$work/a.db" "create table t(x); insert into t values (1), (2)"
q "$work/b.db" "create table t(x); insert into t values (1), (3)"
"$b/sqldiff" "$work/a.db" "$work/b.db" | grep -q 'SET x=3' || die "sqldiff fails"
echo hello > "$work/h.txt"
(cd "$work" && "$b/sqlite3" s.sqlar ".archive --create h.txt") || die "sqlite3 .archive fails"
q "$work/s.sqlar" ".archive --list" | grep -qx h.txt || die "sqlite3 .archive --list fails"
echo "check: sqlite3 runs JSON, FTS5, RTREE, math and .archive; sqldiff runs"
ck_scratch "$version " /bin/sqlite3 --version
ck_end
