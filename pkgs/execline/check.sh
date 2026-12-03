#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of execline on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/execline/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/execline, a static ELF, and a link for each
# command of execline. execline reports the version of pkg.toml (the patch
# of pkg.toml adds --version). execlineb runs scripts with define,
# backtick, if, forx and pipeline through the links. execline reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members execline ./bin/execline ./bin/background ./bin/backtick ./bin/case ./bin/cd ./bin/define ./bin/dollarat ./bin/dollarsharp ./bin/elgetopt ./bin/elgetpositionals ./bin/elglob ./bin/eltest ./bin/emptyenv ./bin/envfile ./bin/exec ./bin/execlineb ./bin/exit ./bin/export ./bin/export-array ./bin/fdblock ./bin/fdclose ./bin/fdmove ./bin/fdreserve ./bin/fdswap ./bin/forbacktickx ./bin/foreground ./bin/forstdin ./bin/forx ./bin/getcwd ./bin/getpid ./bin/heredoc ./bin/homeof ./bin/if ./bin/ifelse ./bin/ifte ./bin/ifthenelse ./bin/importas ./bin/loopwhilex ./bin/multidefine ./bin/multisubstitute ./bin/pipeline ./bin/piperw ./bin/redirfd ./bin/runblock ./bin/shift ./bin/trap ./bin/tryexec ./bin/umask ./bin/unexport ./bin/wait ./bin/withstdinas
ck_static
b=$root/bin
ck_line "execline $version" "$b/execline" --version
export PATH="$b:$PATH"
[ "$("$b/execlineb" -Pc 'define x 42 echo $x')" = 42 ] || die "execlineb define fails"
[ "$("$b/execlineb" -Pc 'backtick -E v { echo static } echo $v')" = static ] || die "execlineb backtick fails"
[ "$("$b/execlineb" -Pc 'ifelse { eltest 1 -eq 1 } { echo yes } echo no')" = yes ] || die "execlineb ifelse fails"
[ "$("$b/execlineb" -Pc 'forx -E i { a b } echo $i' | tr -d '\n')" = ab ] || die "execlineb forx fails"
[ "$("$b/execlineb" -Pc 'pipeline { echo abc } tr a-z A-Z')" = ABC ] || die "execlineb pipeline fails"
[ "$("$b/execline" define y 7 echo '${y}')" = 7 ] || die "execline define fails"
echo "check: execlineb runs define, backtick, ifelse, eltest, forx and pipeline"
ck_scratch "execline $version" /bin/execline --version
ck_end
