"""A small NBD server for the check of libnbd (check.sh).

    python3 -I nbdserve.py SOCKET FILE

Serve the regular FILE as the export "" on the Unix socket SOCKET until
SIGTERM, one thread for each connection. The server uses the fixed
newstyle handshake of the NBD protocol (doc/proto.md of the NBD
project): the options NBD_OPT_GO, NBD_OPT_INFO, NBD_OPT_EXPORT_NAME,
NBD_OPT_LIST and NBD_OPT_ABORT; other options get NBD_REP_ERR_UNSUP
(thus no TLS, no structured replies, no meta contexts). In the
transmission phase: simple replies to NBD_CMD_READ, NBD_CMD_WRITE,
NBD_CMD_FLUSH and NBD_CMD_DISC. Python standard library only.
"""

import os
import signal
import socketserver
import struct
import sys
import threading

NBDMAGIC = b"NBDMAGIC"
IHAVEOPT = 0x49484156454F5054
REPLY_MAGIC = 0x3E889045565A9
REQUEST_MAGIC = 0x25609513
SIMPLE_REPLY_MAGIC = 0x67446698
FLAG_FIXED_NEWSTYLE = 1
FLAG_NO_ZEROES = 2
OPT_EXPORT_NAME, OPT_ABORT, OPT_LIST, OPT_INFO, OPT_GO = 1, 2, 3, 6, 7
REP_ACK, REP_SERVER, REP_INFO = 1, 2, 3
REP_ERR_UNSUP = (1 << 31) + 1
REP_ERR_UNKNOWN = (1 << 31) + 6
INFO_EXPORT = 0
# NBD_FLAG_HAS_FLAGS and NBD_FLAG_SEND_FLUSH.
TX_FLAGS = 1 | 4
CMD_READ, CMD_WRITE, CMD_DISC, CMD_FLUSH = 0, 1, 2, 3
EINVAL, ENOSPC = 22, 28


def recv_exact(sock, n):
    """Read exactly n bytes; raise EOFError at the end of the stream."""
    buf = bytearray()
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            raise EOFError
        buf += chunk
    return bytes(buf)


class Handler(socketserver.BaseRequestHandler):
    """One NBD connection: the handshake, then the transmission phase."""

    def reply(self, opt, rtype, data=b""):
        self.request.sendall(struct.pack(">QIII", REPLY_MAGIC, opt, rtype, len(data)) + data)

    def handshake(self):
        """Give True when the client enters the transmission phase."""
        sock = self.request
        sock.sendall(NBDMAGIC + struct.pack(">QH", IHAVEOPT, FLAG_FIXED_NEWSTYLE | FLAG_NO_ZEROES))
        (cflags,) = struct.unpack(">I", recv_exact(sock, 4))
        size = self.server.size
        while True:
            magic, opt, length = struct.unpack(">QII", recv_exact(sock, 16))
            if magic != IHAVEOPT:
                return False
            data = recv_exact(sock, length) if length else b""
            if opt == OPT_EXPORT_NAME:
                if data != b"":
                    return False
                tail = b"" if cflags & FLAG_NO_ZEROES else bytes(124)
                sock.sendall(struct.pack(">QH", size, TX_FLAGS) + tail)
                return True
            if opt == OPT_ABORT:
                self.reply(opt, REP_ACK)
                return False
            if opt == OPT_LIST:
                self.reply(opt, REP_SERVER, struct.pack(">I", 0))
                self.reply(opt, REP_ACK)
                continue
            if opt in (OPT_INFO, OPT_GO):
                (nlen,) = struct.unpack(">I", data[:4])
                if data[4:4 + nlen] != b"":
                    self.reply(opt, REP_ERR_UNKNOWN)
                    continue
                self.reply(opt, REP_INFO, struct.pack(">HQH", INFO_EXPORT, size, TX_FLAGS))
                self.reply(opt, REP_ACK)
                if opt == OPT_GO:
                    return True
                continue
            self.reply(opt, REP_ERR_UNSUP)

    def handle(self):
        try:
            if self.handshake():
                self.transmission()
        except (EOFError, ConnectionError):
            pass

    def transmission(self):
        sock = self.request
        fd = self.server.fd
        size = self.server.size
        while True:
            magic, _flags, cmd, cookie, offset, length = struct.unpack(
                ">IHHQQI", recv_exact(sock, 28))
            if magic != REQUEST_MAGIC:
                return
            head = struct.pack(">IIQ", SIMPLE_REPLY_MAGIC, 0, cookie)
            if cmd == CMD_DISC:
                return
            if cmd == CMD_READ:
                if offset + length > size:
                    sock.sendall(struct.pack(">IIQ", SIMPLE_REPLY_MAGIC, EINVAL, cookie))
                    continue
                sock.sendall(head + os.pread(fd, length, offset))
            elif cmd == CMD_WRITE:
                data = recv_exact(sock, length)
                if offset + length > size:
                    sock.sendall(struct.pack(">IIQ", SIMPLE_REPLY_MAGIC, ENOSPC, cookie))
                    continue
                os.pwrite(fd, data, offset)
                sock.sendall(head)
            elif cmd == CMD_FLUSH:
                os.fsync(fd)
                sock.sendall(head)
            else:
                sock.sendall(struct.pack(">IIQ", SIMPLE_REPLY_MAGIC, EINVAL, cookie))


class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: nbdserve.py SOCKET FILE")
    path, image = sys.argv[1], sys.argv[2]
    server = Server(path, Handler)
    server.fd = os.open(image, os.O_RDWR)
    server.size = os.fstat(server.fd).st_size

    def stop(_signum, _frame):
        threading.Thread(target=server.shutdown).start()

    signal.signal(signal.SIGTERM, stop)
    server.serve_forever()
    server.server_close()
    os.unlink(path)


if __name__ == "__main__":
    main()
