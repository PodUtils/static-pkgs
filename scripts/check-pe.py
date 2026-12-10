#!/usr/bin/env python3
"""Check a Windows program (a PE file) of a release (T-033).

    python3 -I scripts/check-pe.py [--machine amd64|i386] [--deny DLL]... FILE...

This check replaces check-static.sh of podcrates for a Windows host (the
owner, 2026-12-10). For each FILE it checks:

* the file is a PE image (MZ, PE signature), an executable and not a DLL;
  the raw data of each section and each offset of the headers and the
  tables are inside the file (a damaged file is a fault, exit 1);
* the machine is AMD64 with a PE32+ optional header (default), or i386
  with a PE32 optional header (--machine i386, the stub of NSIS);
* each DLL of the import table and of the delay-import table is a system
  DLL of Windows (the list ALLOW). A DLL of --deny (wintun.dll by
  default) is a fault: the program must load it at run time, not import
  it;
* the certificate table (Authenticode) is empty: a release is signed by
  Sigstore only (the owner, 2026-12-10).

It reads the file only (Python standard library); it runs nothing. Exit 0
when each file passes, 1 with one line for each fault, 2 for a usage error
or a file that cannot be read.
"""

import struct
import sys
from pathlib import Path

# The machines: (IMAGE_FILE_MACHINE, the magic of the optional header).
MACHINES = {"amd64": (0x8664, 0x20B), "i386": (0x14C, 0x10B)}
# The system DLLs of Windows that a program can import. Each one is part
# of Windows; no file of this list ships with a release.
ALLOW = frozenset({
    "advapi32.dll", "bcrypt.dll", "comctl32.dll", "comdlg32.dll", "crypt32.dll",
    "dbghelp.dll", "dnsapi.dll", "gdi32.dll", "iphlpapi.dll", "kernel32.dll",
    "mpr.dll", "msvcrt.dll", "netapi32.dll", "ntdll.dll", "ole32.dll",
    "oleaut32.dll", "powrprof.dll", "secur32.dll", "setupapi.dll",
    "shell32.dll", "shlwapi.dll", "user32.dll", "userenv.dll", "uxtheme.dll",
    "version.dll", "winmm.dll", "wintrust.dll", "ws2_32.dll", "wtsapi32.dll",
})
DENY = ("wintun.dll",)
# The indexes of the data directories.
DIR_IMPORT, DIR_CERT, DIR_DELAY = 1, 4, 13
# IMAGE_FILE_EXECUTABLE_IMAGE and IMAGE_FILE_DLL of the COFF header.
EXECUTABLE, DLL = 0x0002, 0x2000


class Usage(Exception):
    pass


class Bad(Exception):
    pass


def u16(b: bytes, o: int) -> int:
    if o < 0 or o + 2 > len(b):
        raise Bad(f"offset {o} is outside the file")
    return struct.unpack_from("<H", b, o)[0]


def u32(b: bytes, o: int) -> int:
    if o < 0 or o + 4 > len(b):
        raise Bad(f"offset {o} is outside the file")
    return struct.unpack_from("<I", b, o)[0]


class PE:
    """The headers, the sections and the data directories of a PE file."""

    def __init__(self, data: bytes):
        self.b = data
        if data[:2] != b"MZ":
            raise Bad("no MZ header")
        pe = u32(data, 0x3C)
        if data[pe:pe + 4] != b"PE\0\0":
            raise Bad("no PE signature")
        coff = pe + 4
        self.machine = u16(data, coff)
        nsect = u16(data, coff + 2)
        optsize = u16(data, coff + 16)
        self.chars = u16(data, coff + 18)
        opt = coff + 20
        self.magic = u16(data, opt)
        if self.magic == 0x20B:
            ndir_at = opt + 108
        elif self.magic == 0x10B:
            ndir_at = opt + 92
        else:
            raise Bad(f"the optional header has the magic {self.magic:#x}")
        ndir = u32(data, ndir_at)
        if ndir > 16 or ndir_at + 4 + 8 * ndir > opt + optsize:
            raise Bad(f"{ndir} data directories do not fit the optional header")
        self.dirs = [(u32(data, ndir_at + 4 + 8 * i), u32(data, ndir_at + 8 + 8 * i)) for i in range(ndir)]
        self.sections = []
        s = opt + optsize
        for i in range(nsect):
            o = s + 40 * i
            vsize, va, rawsize, raw = u32(data, o + 8), u32(data, o + 12), u32(data, o + 16), u32(data, o + 20)
            if raw + rawsize > len(data):
                raise Bad(f"section {i}: its raw data ({raw:#x}, {rawsize} bytes) is outside the file")
            self.sections.append((va, max(vsize, rawsize), raw, rawsize))

    def dir(self, i: int) -> tuple[int, int]:
        return self.dirs[i] if i < len(self.dirs) else (0, 0)

    def off(self, rva: int) -> int:
        """The file offset of the RVA."""
        for va, size, raw, rawsize in self.sections:
            if va <= rva < va + size:
                if rva - va >= rawsize:
                    raise Bad(f"RVA {rva:#x} is in no raw data of its section")
                return raw + rva - va
        raise Bad(f"RVA {rva:#x} is in no section")

    def cstr(self, rva: int) -> str:
        o = self.off(rva)
        end = self.b.find(b"\0", o, o + 512)
        if end < 0:
            raise Bad(f"the name at RVA {rva:#x} has no end")
        return self.b[o:end].decode("ascii", "replace")

    def dlls(self, i: int) -> list[str]:
        """The DLL names of the import table (i = DIR_IMPORT, 20 bytes for
        each entry, the name at +12) or of the delay-import table (i =
        DIR_DELAY, 32 bytes for each entry, the name at +4)."""
        rva, size = self.dir(i)
        if not rva or not size:
            return []
        step, at = (20, 12) if i == DIR_IMPORT else (32, 4)
        o = self.off(rva)
        out = []
        for n in range(4096):
            e = self.b[o + n * step:o + (n + 1) * step]
            if len(e) < step:
                raise Bad("the import table has no end")
            if not any(e):
                return out
            out.append(self.cstr(u32(e, at)))
        raise Bad("the import table has more than 4096 entries")


def faults(path: Path, machine: str, deny: list[str]) -> tuple[list[str], str]:
    try:
        data = path.read_bytes()
    except OSError as e:
        raise Usage(f"{path}: {e}") from e
    try:
        pe = PE(data)
        out = []
        want_machine, want_magic = MACHINES[machine]
        if pe.machine != want_machine or pe.magic != want_magic:
            out.append(f"{path}: machine {pe.machine:#x}, magic {pe.magic:#x}: not {machine}"
                       f" ({want_machine:#x}, {want_magic:#x})")
        if not pe.chars & EXECUTABLE or pe.chars & DLL:
            out.append(f"{path}: not an executable image (characteristics {pe.chars:#x})")
        dlls = pe.dlls(DIR_IMPORT) + pe.dlls(DIR_DELAY)
        for d in dlls:
            if d.lower() in deny:
                out.append(f"{path}: imports {d}: the program must load it at run time")
            elif d.lower() not in ALLOW:
                out.append(f"{path}: imports {d}: not a system DLL of the list ALLOW")
        if not dlls:
            out.append(f"{path}: no import table")
        cert = pe.dir(DIR_CERT)
        if cert != (0, 0):
            out.append(f"{path}: a certificate table (Authenticode) at {cert[0]:#x}, {cert[1]} bytes")
    except Bad as e:
        return [f"{path}: {e}"], ""
    names = ", ".join(sorted({d.lower() for d in dlls}))
    return out, f"check-pe: {path.name}: {machine}, imports {names}, no certificate table"


def main(argv: list[str]) -> int:
    machine, deny, files = "amd64", list(DENY), []
    args = iter(argv)
    for a in args:
        if a == "--machine":
            machine = next(args, "")
            if machine not in MACHINES:
                raise Usage(f"--machine: one of {sorted(MACHINES)}")
        elif a == "--deny":
            d = next(args, "")
            if not d.lower().endswith(".dll"):
                raise Usage("--deny: the name of a DLL")
            deny.append(d.lower())
        elif a.startswith("-"):
            raise Usage(f"unknown option {a}")
        else:
            files.append(Path(a))
    if not files:
        raise Usage(__doc__.strip().splitlines()[2].strip())
    found = []
    for f in files:
        bad, ok = faults(f, machine, deny)
        found += bad
        if not bad:
            print(ok)
    for fault in found:
        print(f"check-pe: {fault}")
    return 1 if found else 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Usage as e:
        print(f"check-pe: {e}", file=sys.stderr)
        sys.exit(2)
