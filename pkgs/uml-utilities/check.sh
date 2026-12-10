#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work, version and arch.
# Check the assets of a build of uml-utilities on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/uml-utilities/check.sh DIST RELEASE ARCH
#
# The archive holds five static ELF files in ./bin. Each program reports
# the version of pkg.toml (-V and --version). umltest.py is the other
# side of each test: the ubd driver, the mconsole of a UML kernel, and
# the ports of UML machines.
# * uml_mkcow makes a COW file of a backing file; umltest.py writes two
#   sectors into it; uml_moo -b merges it into a new file and (-d) into
#   a copy of the backing file; each result is the expected file.
# * uml_mconsole sends commands to a fake mconsole socket: a reply, a
#   reply in two parts, an error (exit 1), and commands on standard input.
# * uml_switch connects three ports: a broadcast goes to each other port;
#   a frame to a learned MAC goes to that port alone.
# * tunctl makes and removes a tap device in a new user and network
#   namespace, when unshare can make one.
# uml_moo reports its version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="uml_mconsole uml_moo uml_mkcow tunctl uml_switch"
# shellcheck disable=SC2046 # one word for each member.
ck_members uml-utilities $(for p in $progs; do echo "./bin/$p"; done)
ck_static
b=$root/bin
for p in $progs; do
    ck_line "$p (uml-utilities) $version" "$b/$p" --version
    ck_line "$p (uml-utilities) $version" "$b/$p" -V
done
ut() { python3 -I "$here/umltest.py" "$@"; }
# The byte order of the structures of mconsole and uml_switch.
order="<"
[ "$arch" != s390x ] || order=">"

# uml_mkcow and uml_moo. A sector of the COW at the start and one at
# the end of the backing file (64 KiB: 128 sectors).
cd "$work"
python3 -I -c 'import sys; sys.stdout.buffer.write(bytes(i % 251 for i in range(65536)))' > back.img
"$b/uml_mkcow" cow.img back.img || die "uml_mkcow fails"
if "$b/uml_mkcow" cow.img back.img 2> /dev/null; then die "uml_mkcow overwrites a COW file with no -f"; fi
head -c 512 /dev/urandom > s3
head -c 512 /dev/urandom > s127
[ "$(ut cow-write cow.img 3 s3)" = "$work/back.img" ] || die "the COW file does not name $work/back.img"
ut cow-write cow.img 127 s127 > /dev/null
cp back.img want.img
dd if=s3 of=want.img bs=512 seek=3 conv=notrunc 2> /dev/null
dd if=s127 of=want.img bs=512 seek=127 conv=notrunc 2> /dev/null
"$b/uml_moo" -b back.img cow.img merged.img || die "uml_moo -b fails"
cmp want.img merged.img || die "uml_moo -b does not give the merged file"
cp -p back.img copy.img
"$b/uml_moo" -d -b copy.img cow.img || die "uml_moo -d -b fails"
cmp want.img copy.img || die "uml_moo -d does not merge into the backing file"
echo "check: uml_mkcow makes a COW file; uml_moo -b and -d merge two sectors of it"

# uml_mconsole: the machine "test" of HOME/.uml (the socket mconsole).
mkdir -p home/.uml/test
ut mconsole "$order" home/.uml/test/mconsole 8 > mconsole.log &
i=0
until [ -S home/.uml/test/mconsole ]; do
    i=$((i + 1))
    [ "$i" -le 100 ] || die "no mconsole socket of umltest.py"
    sleep 0.1
done
mc() { HOME=$work/home timeout 30 "$b/uml_mconsole" "$@"; }
[ "$(mc test version)" = "OK Linux umltest 6.12.0 #1 um" ] || die "uml_mconsole test version fails"
[ "$(mc "$work/home/.uml/test/mconsole" version 2> /dev/null)" = "OK Linux umltest 6.12.0 #1 um" ] ||
    die "uml_mconsole SOCKET version fails"
mc test help > help.txt || die "uml_mconsole test help fails"
[ "$(head -n1 help.txt)" = "OK first part, second part" ] || die "uml_mconsole does not join a reply in two parts"
grep -q '^    mconsole-version - version of this mconsole program$' help.txt || die "uml_mconsole help has no local commands"
rc=0
got=$(mc test no-such-command) || rc=$?
if [ "$rc" != 1 ] || [ "$got" != "ERR Unknown command" ]; then
    die "uml_mconsole gives '$got' (exit $rc) for an error"
fi
mc test sysrq s > /dev/null || die "uml_mconsole test sysrq s fails"
printf 'stop\n\ngo\nmconsole-version\nversion\n' | mc test > stdin.txt || die "uml_mconsole on standard input fails"
grep -qx '(test) OK ' stdin.txt || die "uml_mconsole on standard input: no reply to stop"
grep -q '(test) uml_mconsole client version 2$' stdin.txt || die "uml_mconsole on standard input: no mconsole-version"
grep -q '(test) OK Linux umltest 6.12.0 #1 um$' stdin.txt || die "uml_mconsole on standard input: no version"
wait
[ "$(wc -l < mconsole.log)" = 8 ] || die "umltest.py did not get 8 requests"
echo "check: uml_mconsole sends version, help, sysrq, stop, go and an unknown command; it reads commands on standard input"

# uml_switch: a switch, three ports.
"$b/uml_switch" -unix "$work/switch.ctl" < /dev/null > switch.log 2>&1 &
sw=$!
i=0
until [ -S switch.ctl ]; do
    i=$((i + 1))
    [ "$i" -le 100 ] || die "uml_switch makes no control socket"
    sleep 0.1
done
ut switch "$order" "$work/switch.ctl" || die "uml_switch does not forward the frames"
kill -INT "$sw"
wait "$sw" 2> /dev/null || true
[ ! -e switch.ctl ] || die "uml_switch does not remove its control socket at SIGINT"
echo "check: uml_switch forwards a broadcast to each port and a frame to a learned MAC to one port"

# tunctl: a tap device in a new user and network namespace.
if command -v unshare > /dev/null 2>&1 && [ -c /dev/net/tun ] && unshare -rn true 2> /dev/null; then
    # shellcheck disable=SC2016 # $1 of the inner shell: the path of tunctl.
    got=$(unshare -rn sh -c '"$1" -b -t umltest0 && "$1" -d umltest0' sh "$b/tunctl" 2>&1) ||
        die "tunctl in a new network namespace fails: $got"
    [ "$got" = "umltest0
Set 'umltest0' nonpersistent" ] || die "tunctl gives '$got'"
    echo "check: tunctl makes and removes the tap device umltest0 in a new network namespace"
else
    echo "check: no unshare -rn or no /dev/net/tun: skip the test of tunctl"
fi
cd /
ck_scratch "uml_moo (uml-utilities) $version" /bin/uml_moo --version
ck_end
