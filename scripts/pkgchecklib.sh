# shellcheck disable=SC2034 # check.sh reads the variables of ck_start.
# The common functions of the check of a package of T-016. The check.sh
# of the package sources this file (scripts/pkgchecklib.sh).
#
#   CHECK_STATIC=PATH sh pkgs/NAME/check.sh DIST RELEASE ARCH
#
# CHECK_STATIC is scripts/check-static.sh of PodUtils/podcrates (no
# PT_INTERP, no DT_NEEDED).

die() { echo "check: $*" >&2; exit 1; }

# Start the check of the package of the directory HERE with the
# arguments DIST RELEASE ARCH of check.sh: set name, version, dist,
# release, arch, work (a new directory) and root (the archive PART,
# unpacked; PART is the name of the package when not given).
ck_start() {
    [ "$#" -ge 4 ] || { echo "usage: check.sh DIST RELEASE ARCH" >&2; exit 2; }
    here=$1 dist=$2 release=$3 arch=$4
    : "${CHECK_STATIC:?the path of check-static.sh of podcrates}"
    name=$(python3 -I "$here/../../scripts/pkg.py" get "$here" name)
    version=$(python3 -I "$here/../../scripts/pkg.py" get "$here" version)
    work=$(mktemp -d)
    image=static-pkgs-check-$name-$$
    trap 'rm -rf "$work"; docker rmi -f "$image" > /dev/null 2>&1 || true' EXIT
    root=$work/root
    mkdir "$root"
    ck_archive "${5:-$name}"
}

# Check that the archive PART-RELEASE-linux-ARCH.tar.gz exists and unpack
# it into the root.
ck_archive() {
    a=$dist/$1-$release-linux-$arch.tar.gz
    [ -f "$a" ] || die "no asset $a"
    tar -xzf "$a" -C "$root"
}

# Check that the members (not the directories) of the archive PART are
# the words, in any order.
ck_members() {
    m_a=$dist/$1-$release-linux-$arch.tar.gz
    shift
    tar -tzf "$m_a" | grep -v '/$' | sort > "$work/members.got"
    printf '%s\n' "$@" | sort > "$work/members.want"
    diff -u "$work/members.want" "$work/members.got" || die "the members of $m_a are not the expected members (above)"
    echo "check: $(wc -l < "$work/members.got") members of $(basename "$m_a")"
}

# Run check-static.sh on each ELF file of the root.
ck_static() {
    find "$root" -type f | sort | while read -r s_f; do
        [ "$(head -c 4 "$s_f" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || continue
        sh "$CHECK_STATIC" "$s_f" > /dev/null || die "$s_f is not static"
        echo "$s_f"
    done > "$work/elf.txt"
    [ -s "$work/elf.txt" ] || die "no ELF file in the archive"
    echo "check: $(wc -l < "$work/elf.txt") static ELF files"
}

# Check that the first line of the output of the command (stdout and
# stderr) has the text TEXT: ck_line TEXT COMMAND...
ck_line() {
    l_want=$1
    shift
    l_got=$("$@" 2>&1 | head -n1) || true
    case $l_got in *"$l_want"*) ;; *) die "$* gives '$l_got', not '$l_want'" ;; esac
    echo "check: $(basename "$1"): $l_got"
}

# Run the command (a path in the root, then its arguments) in an empty
# container (scratch) with no network; check that its first line has
# the text TEXT. With no docker command, tell so and skip the step.
ck_scratch() {
    c_want=$1
    shift
    if ! command -v docker > /dev/null 2>&1; then
        echo "check: no docker command: skip the test in a scratch container"
        return 0
    fi
    tar -C "$root" -cf - . | docker import - "$image" > /dev/null
    c_got=$(docker run --rm --network none "$image" "$@" 2>&1 | head -n1) || true
    case $c_got in *"$c_want"*) ;; *) die "$* in a scratch container gives '$c_got'" ;; esac
    echo "check: $1 in a scratch container: $c_got"
}

# Run the command as root: directly when the check runs as root, else
# with sudo -n (the runners of GitHub). Exit 77 when neither works.
ck_root() {
    if [ "$(id -u)" = 0 ]; then
        "$@"
    elif sudo -n true 2> /dev/null; then
        # env -i: no SUDO_* variables (sudoedit refuses a run via sudo).
        sudo -n env -i PATH="$PATH" "$@"
    else
        echo "check: no root and no sudo: cannot run $1" >&2
        return 77
    fi
}

# Give the reason when a FUSE mount by the ELF file of the root cannot
# work on this runner, else nothing. qemu-user copies the messages of
# /dev/fuse with no change: they have the byte order of the kernel of
# the runner (little-endian). A big-endian program (s390x) reads wrong
# headers, and the kernel waits for ever for the answer to FUSE_INIT.
ck_fuse_foreign() {
    [ -n "$(python3 -I "$here/../../scripts/pkg.py" host "$arch" emulate)" ] || return 0
    [ "$(od -An -tx1 -j5 -N1 "$1" | tr -d ' ')" = 02 ] || return 0
    echo "qemu-user does not change the byte order of the FUSE messages for the big-endian $arch"
}

# Check the list of the static link (scripts/pkg.py linked) and end.
ck_end() {
    python3 -I "$here/../../scripts/pkg.py" linked "$here" "$dist/$name-$release-linux-$arch.linked.txt" "$dist/../source"
    echo "check: $name $release linux-$arch: the assets pass"
}
