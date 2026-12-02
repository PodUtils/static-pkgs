#!/usr/bin/env python3
"""The tar stream and the inode reader of the --tar=f test of check.sh.

  python3 -I tartest.py tar > STREAM
  python3 -I tartest.py inode IMAGE NID

tar: write to stdout a tar stream (PAX) with each property that podvm
needs: numeric owners, a setuid file, a hard link, a symbolic link, a
directory whose entry comes after its files, and the xattrs
system.posix_acl_access, security.capability and user.* (SCHILY.xattr.*).
inode: read the inode NID of the EROFS image IMAGE (dump.erofs --path
gives the NID), and print one line "mode MODE uid UID gid GID" (MODE in
octal, with the setuid bit) and one line "xattr NAME HEX" for each xattr,
sorted. The reader is independent of erofs-utils: it reads the on-disk
format (include/erofs_fs.h of erofs-utils) with struct.

EXPECT gives the properties of the stream; check.sh compares them with
the output of dump.erofs, fsck.erofs --extract and this reader.

Exit 1 for an image that the reader does not support, 2 for a usage
error.
"""

import io
import struct
import sys
import tarfile

# security.capability, VFS_CAP_REVISION_2 with the effective bit:
# CAP_NET_BIND_SERVICE (bit 10) permitted.
CAP = struct.pack("<IIIII", 0x02000001, 1 << 10, 0, 0, 0)
# system.posix_acl_access, POSIX_ACL_XATTR_VERSION 2: user::rw-,
# user:1234:rw-, group::r--, mask::rw-, other::---.
ACL = struct.pack("<I", 2) + b"".join(struct.pack("<HHI", tag, perm, uid) for tag, perm, uid in (
    (0x01, 6, 0xFFFFFFFF), (0x02, 6, 1234), (0x04, 4, 0xFFFFFFFF),
    (0x10, 6, 0xFFFFFFFF), (0x20, 0, 0xFFFFFFFF)))
UID, GID = 1234, 5678
DIR_UID, DIR_GID, DIR_MODE, DIR_MTIME = 42, 43, 0o750, 1700000000
FILE_MTIME = 1600000000
DATA = b"erofs-utils tar test\n" * 4096

# PATH: (mode with type, uid, gid, xattrs) of each entry in the image.
EXPECT = {
    "/d": (0o040750, DIR_UID, DIR_GID, {"user.late": b"dir"}),
    "/d/suid": (0o104755, UID, GID, {"security.capability": CAP}),
    "/d/hard": (0o104755, UID, GID, {"security.capability": CAP}),
    "/d/acl": (0o100640, UID, GID, {"system.posix_acl_access": ACL, "user.test": b"hello"}),
    "/d/sym": (0o120777, UID, GID, {}),
}

PREFIX = {1: "user.", 2: "system.posix_acl_access", 3: "system.posix_acl_default",
          4: "trusted.", 6: "security."}


def pax(xattrs: dict) -> dict:
    """The PAX records of the xattrs. tarfile writes the bytes of each value
    (hdrcharset=BINARY when a value is not UTF-8)."""
    return {f"SCHILY.xattr.{k}": v.decode("utf-8", "surrogateescape") for k, v in xattrs.items()}


def member(name: str, kind: bytes, mode: int, uid: int, gid: int, mtime: int, xattrs: dict,
           link: str = "", size: int = 0) -> tarfile.TarInfo:
    t = tarfile.TarInfo(name)
    t.type, t.mode, t.uid, t.gid, t.mtime = kind, mode, uid, gid, mtime
    t.uname = t.gname = ""
    t.linkname, t.size = link, size
    t.pax_headers = pax(xattrs)
    return t


def write_tar() -> None:
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w", format=tarfile.PAX_FORMAT) as tar:
        # The files of d/ first; the entry of d/ comes last.
        tar.addfile(member("d/suid", tarfile.REGTYPE, 0o4755, UID, GID, FILE_MTIME,
                           EXPECT["/d/suid"][3], size=len(DATA)), io.BytesIO(DATA))
        tar.addfile(member("d/hard", tarfile.LNKTYPE, 0o4755, UID, GID, FILE_MTIME, {}, link="d/suid"))
        tar.addfile(member("d/acl", tarfile.REGTYPE, 0o640, UID, GID, FILE_MTIME,
                           EXPECT["/d/acl"][3], size=6), io.BytesIO(b"hello\n"))
        tar.addfile(member("d/sym", tarfile.SYMTYPE, 0o777, UID, GID, FILE_MTIME, {}, link="suid"))
        tar.addfile(member("d/", tarfile.DIRTYPE, DIR_MODE, DIR_UID, DIR_GID, DIR_MTIME,
                           EXPECT["/d"][3]))
    sys.stdout.buffer.write(out.getvalue())


def read_inode(image: str, nid: int) -> None:
    with open(image, "rb") as f:
        img = f.read()
    (magic, _, _, blkszbits, _, _, _, _, _, _, meta_blkaddr, xattr_blkaddr) = struct.unpack_from(
        "<IIIBBHQQIIII", img, 1024)
    if magic != 0xE0F5E1E2:
        sys.exit(f"tartest: {image} has no EROFS superblock")
    incompat = struct.unpack_from("<I", img, 1024 + 80)[0]
    if incompat & 0x100:
        sys.exit(f"tartest: {image} has a metabox; the reader does not support it")
    pos = (meta_blkaddr << blkszbits) + nid * 32
    i_format, icount, mode = struct.unpack_from("<HHH", img, pos)
    # i_uid and i_gid are at the byte 24 of each form.
    if i_format & 1:
        uid, gid = struct.unpack_from("<II", img, pos + 24)
        isize = 64
    else:
        uid, gid = struct.unpack_from("<HH", img, pos + 24)
        isize = 32
    print(f"mode {mode:o} uid {uid} gid {gid}")
    if not icount:
        return
    xpos = pos + isize
    end = xpos + 12 + 4 * (icount - 1)
    shared = img[xpos + 4]
    ids = struct.unpack_from(f"<{shared}I", img, xpos + 12)
    lines = []

    def entry(at: int) -> int:
        nlen, index, vsize = struct.unpack_from("<BBH", img, at)
        if index & 0x80 or index not in PREFIX:
            sys.exit(f"tartest: nid {nid}: xattr name index {index:#x} is not supported")
        name = PREFIX[index] + img[at + 4:at + 4 + nlen].decode()
        value = img[at + 4 + nlen:at + 4 + nlen + vsize]
        lines.append(f"xattr {name} {value.hex()}")
        return at + ((4 + nlen + vsize + 3) & ~3)

    for i in ids:
        entry((xattr_blkaddr << blkszbits) + 4 * i)
    at = xpos + 12 + 4 * shared
    while at < end:
        at = entry(at)
    for line in sorted(lines):
        print(line)


def main(argv: list[str]) -> int:
    if argv == ["tar"]:
        write_tar()
    elif len(argv) == 3 and argv[0] == "inode":
        read_inode(argv[1], int(argv[2]))
    elif argv == ["expect"]:
        # One line for each entry: PATH MODE UID GID, then its xattrs.
        for path, (mode, uid, gid, xattrs) in sorted(EXPECT.items()):
            print(f"{path} mode {mode:o} uid {uid} gid {gid}")
            for k, v in sorted(xattrs.items()):
                print(f"{path} xattr {k} {v.hex()}")
    else:
        print("usage: tartest.py tar | expect | inode IMAGE NID", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
