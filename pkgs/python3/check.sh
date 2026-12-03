#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of CPython on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/python3/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/python3.X (a static ELF), the links python3
# and python, and the standard library in ./lib/python3.X. python3
# reports the version of pkg.toml, finds its prefix in the archive, and
# imports the modules of the libraries of the build. A test script uses
# ssl, hashlib, sqlite3, zlib, bz2, lzma, zstd, ctypes, decimal, uuid,
# json, pyexpat, subprocess and threads. python3 runs the same imports in
# a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
x=$(echo "$version" | cut -d. -f1-2)
a=$dist/python3-$release-linux-$arch.tar.gz
tar -tzf "$a" | grep -v '/$' | grep -v "^\./lib/python$x/" | sort > "$work/members.got"
printf '%s\n' ./bin/python "./bin/python$x" ./bin/python3 | sort > "$work/members.want"
diff -u "$work/members.want" "$work/members.got" || die "the members of $a out of lib/ are not the expected members"
tar -tzf "$a" | grep -qx "\./lib/python$x/os.py" || die "$a has no ./lib/python$x/os.py"
ck_static
b=$root/bin/python3
ck_line "Python $version" "$b" --version
mods="ssl, hashlib, sqlite3, zlib, bz2, lzma, compression.zstd, ctypes, readline, curses, curses.panel, decimal, uuid, json, xml.parsers.expat, socket, select, mmap, subprocess, threading, multiprocessing, asyncio, zoneinfo, dbm.sqlite3"
"$b" -I -c "import $mods" || die "python3 cannot import a module"
[ "$("$b" -I -c 'import sys; print(sys.prefix)')" = "$root" ] || die "python3 does not find its prefix $root"
cat > "$work/t.py" << 'PY'
import bz2, ctypes, decimal, hashlib, json, lzma, sqlite3, ssl, subprocess, sys, threading, uuid, zlib
import compression.zstd as zstd
import xml.etree.ElementTree as ET
data = b"static python " * 1000
for mod in (zlib, bz2, lzma, zstd):
    assert mod.decompress(mod.compress(data)) == data, mod.__name__
assert hashlib.sha256(b"abc").hexdigest().startswith("ba7816bf")
assert hashlib.sha3_256(b"").hexdigest().startswith("a7ffc6f8")
assert "OpenSSL" in ssl.OPENSSL_VERSION, ssl.OPENSSL_VERSION
ctx = ssl.create_default_context()
assert ctx.verify_mode == ssl.CERT_REQUIRED
db = sqlite3.connect(":memory:")
db.execute("create virtual table t using fts5(x)")
db.execute("insert into t values ('hello static world')")
assert db.execute("select count(*) from t where t match 'static'").fetchone()[0] == 1
assert ctypes.sizeof(ctypes.c_int) == 4
cb = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int)(lambda v: v * 2)
assert cb(21) == 42
assert str(decimal.Decimal(1) / decimal.Decimal(7))[:8] == "0.142857"
assert uuid.uuid4().version == 4
assert ET.fromstring("<a><b>x</b></a>").find("b").text == "x"
assert json.loads(json.dumps({"a": [1, 2]})) == {"a": [1, 2]}
out = subprocess.run([sys.executable, "-c", "print(6 * 7)"], capture_output=True, text=True).stdout
assert out.strip() == "42", out
r = []
ts = [threading.Thread(target=r.append, args=(i,)) for i in range(4)]
[t.start() for t in ts]
[t.join() for t in ts]
assert sorted(r) == [0, 1, 2, 3]
print("ok", ssl.OPENSSL_VERSION, "SQLite", sqlite3.sqlite_version)
PY
"$b" -I "$work/t.py" || die "the test script fails"
echo "check: python3 runs the test of the modules: $("$b" -I "$work/t.py")"
ck_scratch "Python $version" /bin/python3 --version
ck_scratch "ok" /bin/python3 -I -c "import $mods; print('ok')"
ck_end
