"""The test peers of pkgs/uml-utilities/check.sh: the parts of a UML
machine that the tools talk to.

  umltest.py cow-write COW SECTOR FILE  write the 512 bytes of FILE into
      sector SECTOR of the COW file (version 3) and set its bit, as the
      ubd driver of the UML kernel does.
  umltest.py mconsole ORDER SOCKET N  serve N requests of the mconsole
      protocol (version 2) on the unix datagram socket SOCKET.
  umltest.py switch ORDER CTL  connect three ports to the uml_switch of
      the control socket CTL and send frames between them.

ORDER: "<" or ">", the byte order of the host of the binaries (">" for
s390x). The structures of mconsole and uml_switch are in the order of
the host; the header of a COW file is big-endian.
"""
import os
import socket
import struct
import sys

COW_MAGIC = 0x4F4F4F4D
COW_HEADER = ">IIIQIII4096s"
MCONSOLE_MAGIC = 0xCAFEBABE
MCONSOLE_DATA = 512
SWITCH_MAGIC = 0xFEEDFACE


def fail(text):
    print(f"umltest: {text}", file=sys.stderr)
    sys.exit(1)


def round_up(x, align):
    return (x + align - 1) // align * align


def cow_write(path, sector, data_path):
    data = open(data_path, "rb").read()
    with open(path, "r+b") as f:
        raw = f.read(struct.calcsize(COW_HEADER))
        magic, version, _mtime, size, sectorsize, align, fmt, backing = struct.unpack(COW_HEADER, raw)
        if magic != COW_MAGIC or version != 3 or fmt != 0:
            fail(f"{path}: not a COW file of version 3 (magic {magic:#x}, version {version})")
        if len(data) != sectorsize or sector >= size // sectorsize:
            fail(f"{path}: sector {sector} of {sectorsize} bytes is not in the file")
        bitmap_offset = round_up(struct.calcsize(COW_HEADER), align)
        bitmap_len = round_up(round_up(size, sectorsize) // sectorsize, 8) // 8
        data_offset = round_up(bitmap_offset + bitmap_len, align)
        f.seek(bitmap_offset + sector // 8)
        byte = f.read(1)[0] | (1 << (sector % 8))
        f.seek(bitmap_offset + sector // 8)
        f.write(bytes([byte]))
        f.seek(data_offset + sector * sectorsize)
        f.write(data)
    print(backing.rstrip(b"\0").decode())


def mconsole(order, path, count):
    """Answer as mconsole_kern.c: one reply, or more (the flag "more")."""
    req = struct.Struct(order + "III%ds" % MCONSOLE_DATA)
    rep = struct.Struct(order + "III%ds" % MCONSOLE_DATA)
    s = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
    s.bind(path)
    s.settimeout(30)
    for _ in range(count):
        try:
            raw, peer = s.recvfrom(4096)
        except socket.timeout:
            fail("mconsole: no request in 30 s")
        magic, version, length, data = req.unpack(raw[:req.size].ljust(req.size, b"\0"))
        if magic != MCONSOLE_MAGIC or version != 2:
            fail(f"bad request: magic {magic:#x}, version {version}")
        cmd = data[:length].decode()
        if cmd == "version":
            parts = [(0, "Linux umltest 6.12.0 #1 um")]
        elif cmd == "help":
            parts = [(0, "first part, "), (0, "second part")]
        elif cmd == "stop" or cmd == "go" or cmd.startswith("sysrq "):
            parts = [(0, "")]
        else:
            parts = [(1, "Unknown command")]
        for i, (err, text) in enumerate(parts):
            more = int(i < len(parts) - 1)
            body = text.encode()
            s.sendto(rep.pack(err, more, len(body), body), peer)
        print(f"umltest: mconsole: {cmd!r}", flush=True)
    s.close()


def abstract(name):
    """A full abstract name, as the daemon transport of UML binds it."""
    return b"\0" + name.encode().ljust(107, b"\0")


def port(order, ctl, name):
    data = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
    data.bind(abstract(name))
    data.settimeout(10)
    c = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    c.settimeout(10)
    c.connect(ctl)
    sun = struct.pack(order + "H", socket.AF_UNIX) + abstract(name)
    c.sendall(struct.pack(order + "IIi", SWITCH_MAGIC, 3, 0) + sun)
    reply = b""
    while len(reply) < 110:
        chunk = c.recv(110 - len(reply))
        if not chunk:
            fail("uml_switch closed the control connection")
        reply += chunk
    family = struct.unpack(order + "H", reply[:2])[0]
    if family != socket.AF_UNIX:
        fail(f"uml_switch gives the family {family}, not AF_UNIX")
    # The data socket of uml_switch has an abstract name (bind_data_socket).
    return c, data, reply[2:]


def frame(dest, src, text):
    return dest + src + b"\x08\x00" + text.encode().ljust(46, b"\0")


def expect(sock, want, label):
    try:
        got = sock.recv(2048)
    except socket.timeout:
        fail(f"{label}: no frame")
    if got != want:
        fail(f"{label}: another frame")
    print(f"umltest: switch: {label}")


def nothing(sock, label):
    sock.settimeout(1)
    try:
        sock.recv(2048)
    except socket.timeout:
        print(f"umltest: switch: {label}")
        return
    fail(f"{label}: a frame came")


def switch(order, ctl):
    """Three ports: a broadcast goes to each other port; after uml_switch
    learns the MAC of a port, a frame to that MAC goes to it alone."""
    mac_a, mac_b, bcast = b"\x02\0\0\0\0\x0a", b"\x02\0\0\0\0\x0b", b"\xff" * 6
    tag = str(os.getpid())
    ports = [port(order, ctl, f"umltest-{n}-{tag}") for n in "abc"]
    (_, a, data), (_, b, data_b), (_, c, data_c) = ports
    if not data == data_b == data_c or data[:1] != b"\0":
        fail("uml_switch gives two data sockets, or not an abstract name")
    f1 = frame(bcast, mac_a, "broadcast from a")
    a.sendto(f1, data)
    expect(b, f1, "a to broadcast, b gets it")
    expect(c, f1, "a to broadcast, c gets it")
    f2 = frame(mac_a, mac_b, "b to a")
    b.sendto(f2, data)
    expect(a, f2, "b to the MAC of a, a gets it")
    nothing(c, "b to the MAC of a, c gets nothing")
    f3 = frame(mac_b, mac_a, "a to b")
    a.sendto(f3, data)
    expect(b, f3, "a to the MAC of b, b gets it")
    nothing(c, "a to the MAC of b, c gets nothing")
    for p in ports:
        p[0].close()
        p[1].close()


def main(argv):
    if len(argv) == 5 and argv[1] == "cow-write":
        cow_write(argv[2], int(argv[3]), argv[4])
    elif len(argv) == 5 and argv[1] == "mconsole" and argv[2] in ("<", ">"):
        mconsole(argv[2], argv[3], int(argv[4]))
    elif len(argv) == 4 and argv[1] == "switch" and argv[2] in ("<", ">"):
        switch(argv[2], argv[3])
    else:
        fail("usage: umltest.py cow-write COW SECTOR FILE | mconsole ORDER SOCKET N | switch ORDER CTL")


if __name__ == "__main__":
    main(sys.argv)
