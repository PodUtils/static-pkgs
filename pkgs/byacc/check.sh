#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of Berkeley yacc on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/byacc/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/yacc, a static ELF, and the link byacc. yacc
# reports the version of pkg.toml and writes a parser and its header from
# a grammar. yacc reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members byacc ./bin/yacc ./bin/byacc
ck_static
b=$root/bin
ck_line "$version" "$b/yacc" -V
ck_line "$version" "$b/byacc" -V
cat > "$work/g.y" << 'G'
%token NUM
%%
e : e '+' NUM | NUM ;
%%
G
(cd "$work" && "$b/yacc" -d -b g g.y) || die "yacc fails on a grammar"
grep -q 'yyparse' "$work/g.tab.c" || die "yacc writes no parser"
grep -q 'NUM' "$work/g.tab.h" || die "yacc writes no header"
echo "check: yacc writes a parser and its header"
ck_scratch "$version" /bin/yacc -V
ck_end
