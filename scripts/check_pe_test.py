#!/usr/bin/env python3
"""The self-test of scripts/check-pe.py (T-033).

    python3 -I scripts/check_pe_test.py

It writes small PE files (one section, an import table and a delay-import
table) and checks the verdict of check-pe.py on each: a correct program,
each fault, and damaged files (each offset outside the file). A damaged
file must give exit 1 with one line, never a traceback. Exit 0 when each
case passes.
"""

import random
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
FAILED: list[str] = []


def case(what: str, got, want) -> None:
    ok = got == want
    print(f"{'ok  ' if ok else 'FAIL'} {what}" + ("" if ok else f": got {got!r}, want {want!r}"))
    if not ok:
        FAILED.append(what)


def pe(machine=0x8664, magic=0x20B, chars=0x0022, dlls=("kernel32.dll",), delay=(), cert=(0, 0)) -> bytes:
    """A PE file: the headers at 0, one section at the file offset 0x200
    (RVA 0x1000, 0x400 bytes) with the import table at RVA 0x1000, the
    delay-import table at RVA 0x1100 and the DLL names from RVA 0x1200."""
    ndir = 16
    optsize = (112 if magic == 0x20B else 96) + 8 * ndir
    b = bytearray(0x600)
    b[0:2] = b"MZ"
    struct.pack_into("<I", b, 0x3C, 0x40)
    b[0x40:0x44] = b"PE\0\0"
    coff = 0x44
    struct.pack_into("<HHIIIHH", b, coff, machine, 1, 0, 0, 0, optsize, chars)
    opt = coff + 20
    struct.pack_into("<H", b, opt, magic)
    ndir_at = opt + (108 if magic == 0x20B else 92)
    struct.pack_into("<I", b, ndir_at, ndir)
    names = 0x1200
    imp = bytearray()
    for d in dlls:
        imp += struct.pack("<IIIII", 0, 0, 0, names, 0)
        b[0x200 + names - 0x1000:0x200 + names - 0x1000 + len(d)] = d.encode()
        names += len(d) + 1
    imp += bytes(20)
    b[0x200:0x200 + len(imp)] = imp
    dly = bytearray()
    for d in delay:
        dly += struct.pack("<IIIIIIII", 1, names, 0, 0, 0, 0, 0, 0)
        b[0x200 + names - 0x1000:0x200 + names - 0x1000 + len(d)] = d.encode()
        names += len(d) + 1
    if delay:
        dly += bytes(32)
        b[0x300:0x300 + len(dly)] = dly
    dirs = {1: (0x1000, len(imp)), 4: cert, 13: (0x1100, len(dly)) if delay else (0, 0)}
    for i, (rva, size) in dirs.items():
        struct.pack_into("<II", b, ndir_at + 4 + 8 * i, rva, size)
    sect = opt + optsize
    b[sect:sect + 8] = b".idata\0\0"
    struct.pack_into("<IIII", b, sect + 8, 0x400, 0x1000, 0x400, 0x200)
    return bytes(b)


def run(tmp: Path, data: bytes, *opts: str) -> tuple[int, str]:
    f = tmp / "t.exe"
    f.write_bytes(data)
    p = subprocess.run([sys.executable, "-I", str(HERE / "check-pe.py"), *opts, str(f)],
                       capture_output=True, text=True, check=False)
    return p.returncode, p.stdout + p.stderr


def main() -> int:
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        rc, out = run(tmp, pe(dlls=("KERNEL32.dll", "ws2_32.dll")))
        case("a program of amd64 with system DLLs passes", (rc, "imports kernel32.dll, ws2_32.dll" in out), (0, True))
        rc, out = run(tmp, pe(machine=0x14C, magic=0x10B), "--machine", "i386")
        case("a program of i386 passes with --machine i386", rc, 0)
        case("a program of i386 fails as amd64", run(tmp, pe(machine=0x14C, magic=0x10B))[0], 1)
        case("arm64 fails", run(tmp, pe(machine=0xAA64))[0], 1)
        rc, out = run(tmp, pe(dlls=("kernel32.dll", "wintun.dll")))
        case("an import of wintun.dll fails", (rc, "load it at run time" in out), (1, True))
        rc, out = run(tmp, pe(delay=("wintun.dll",)))
        case("a delay import of wintun.dll fails", (rc, "load it at run time" in out), (1, True))
        rc, out = run(tmp, pe(dlls=("kernel32.dll", "libgcc_s_seh-1.dll")))
        case("a DLL that is not of Windows fails", (rc, "not a system DLL" in out), (1, True))
        case("--deny adds a DLL", run(tmp, pe(dlls=("kernel32.dll", "user32.dll")), "--deny", "USER32.DLL")[0], 1)
        case("no import table fails", run(tmp, pe(dlls=()))[0], 1)
        rc, out = run(tmp, pe(cert=(0x600, 0x10)))
        case("a certificate table fails", (rc, "Authenticode" in out), (1, True))
        case("a DLL image fails", run(tmp, pe(chars=0x2022))[0], 1)
        case("not an executable image fails", run(tmp, pe(chars=0x0020))[0], 1)
        case("no MZ fails", run(tmp, b"ZM" + pe()[2:])[0], 1)
        case("an empty file fails", run(tmp, b"")[0], 1)
        case("a usage error gives 2", run(tmp, pe(), "--machine", "mips")[0], 2)
        good = pe(dlls=("kernel32.dll",), delay=("advapi32.dll",))
        # Each offset outside the file: a cut file, and random values in
        # the headers, the section table and the tables.
        bad = [n for n in range(0, len(good), 7) if run(tmp, good[:n])[0] != 1]
        case("each cut file fails with exit 1", bad, [])
        rnd = random.Random(33)
        tracebacks = []
        for i in range(300):
            b = bytearray(good)
            for _ in range(rnd.randrange(1, 6)):
                o = rnd.choice([0x3C, 0x46, 0x54, 0x58]) if rnd.random() < 0.3 else rnd.randrange(0x40, 0x340)
                struct.pack_into("<I", b, o, rnd.choice([0, 0xFFFFFFFF, 0x7FFFFFFF, len(b), rnd.randrange(1 << 32)]))
            rc, out = run(tmp, bytes(b))
            if rc not in (0, 1) or "Traceback" in out:
                tracebacks.append(i)
        case("damaged files give exit 0 or 1, no traceback", tracebacks, [])
    print(f"check_pe_test: {len(FAILED)} failures")
    return 1 if FAILED else 0


if __name__ == "__main__":
    sys.exit(main())
