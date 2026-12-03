#!/bin/sh
# shellcheck disable=SC2154 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of cryptsetup on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/cryptsetup/check.sh DIST RELEASE ARCH
#
# The archive holds ./bin/cryptsetup, ./bin/veritysetup and
# ./bin/integritysetup, static ELF files that report the version of
# pkg.toml. In files (no device mapper, no root): cryptsetup makes a LUKS2
# header with PBKDF2 and with Argon2id, adds a key, opens the header with
# each key, and dumps it; veritysetup makes and verifies a hash tree;
# integritysetup makes and dumps a superblock (with the device mapper of
# the kernel; else it refuses a file of zeros). cryptsetup reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
progs="cryptsetup veritysetup integritysetup"
# shellcheck disable=SC2046 # one word for each program.
ck_members cryptsetup $(for p in $progs; do echo "./bin/$p"; done)
ck_static
b=$root/bin
for p in $progs; do
    ck_line "$p $version" "$b/$p" --version
done
cs() { "$b/cryptsetup" --disable-locks "$@"; }
printf 'pass one' > "$work/k1"
printf 'pass two' > "$work/k2"
truncate -s 32M "$work/luks.img"
cs --debug isLuks "$work/luks.img" 2>&1 | grep -q "Crypto backend (OpenSSL .*\[argon2\]" ||
    die "cryptsetup has no OpenSSL backend with Argon2"
cs luksFormat -q --type luks2 --pbkdf pbkdf2 --pbkdf-force-iterations 1000 --key-file "$work/k1" \
    "$work/luks.img" || die "luksFormat fails"
cs isLuks "$work/luks.img" || die "isLuks fails"
cs luksAddKey -q --pbkdf argon2id --pbkdf-memory 32 --pbkdf-force-iterations 4 --key-file "$work/k1" \
    "$work/luks.img" "$work/k2" || die "luksAddKey with Argon2id fails"
cs open --test-passphrase --key-file "$work/k1" "$work/luks.img" || die "the first key does not open the header"
cs open --test-passphrase --key-file "$work/k2" "$work/luks.img" || die "the second key does not open the header"
if cs open --test-passphrase --key-file "$work/k1" --key-slot 1 "$work/luks.img" 2> /dev/null; then
    die "the first key opens the slot of the second key"
fi
cs luksDump "$work/luks.img" > "$work/dump.txt"
grep -q 'argon2id' "$work/dump.txt" || die "luksDump gives no argon2id slot"
grep -q 'pbkdf2' "$work/dump.txt" || die "luksDump gives no pbkdf2 slot"
cs luksUUID "$work/luks.img" | grep -Eq '^[0-9a-f-]{36}$' || die "luksUUID fails"
echo "check: cryptsetup makes a LUKS2 header, adds an Argon2id key and opens it with each key"
seq 1 200000 > "$work/data"
truncate -s 4M "$work/data"
"$b/veritysetup" format "$work/data" "$work/hash" > "$work/verity.txt" || die "veritysetup format fails"
rh=$(sed -n 's/^Root hash:[[:space:]]*//p' "$work/verity.txt")
[ -n "$rh" ] || die "veritysetup format gives no root hash"
"$b/veritysetup" verify "$work/data" "$work/hash" "$rh" || die "veritysetup verify fails"
printf 'X' | dd of="$work/data" bs=1 seek=100 conv=notrunc 2> /dev/null
if "$b/veritysetup" verify "$work/data" "$work/hash" "$rh" 2> /dev/null; then
    die "veritysetup verify passes on changed data"
fi
echo "check: veritysetup makes a hash tree, verifies the data, and finds a change"
# integritysetup format needs dm-integrity of the kernel (root and
# /dev/mapper/control). With no device mapper, integritysetup dump finds
# no superblock in a file of zeros.
truncate -s 16M "$work/integrity.img"
if "$b/integritysetup" format -q --batch-mode "$work/integrity.img" > /dev/null 2>&1; then
    "$b/integritysetup" dump "$work/integrity.img" | grep -q 'tag_size' || die "integritysetup dump fails"
    echo "check: integritysetup makes and dumps a superblock"
else
    "$b/integritysetup" dump "$work/integrity.img" 2>&1 | grep -q 'is not a valid INTEGRITY device' ||
        die "integritysetup dump does not refuse a file of zeros"
    echo "check: no device mapper: integritysetup dump refuses a file of zeros"
fi
ck_scratch "cryptsetup $version" /bin/cryptsetup --version
ck_end
