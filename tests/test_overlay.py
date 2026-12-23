import argparse
import struct
import sys
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
DEFAULT_BASE = r"D:\Standard Procedures\Standard_Procedures.pck.orig"
GDSC_MAGIC = b"GDSCe\x00\x00\x00"


def read_pck_names(path):
    with open(path, "rb") as f:
        magic, version, major, minor, patch, flags, base, index = struct.unpack("<4s5I2Q", f.read(40))
        assert (magic, version) == (b"GDPC", 4), (magic, version)
        f.seek(index)
        (count,) = struct.unpack("<I", f.read(4))
        names = set()
        for _ in range(count):
            (size,) = struct.unpack("<I", f.read(4))
            name = f.read(size).rstrip(b"\x00").decode()
            f.seek(36, 1)
            names.add(name)
        return names


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("overlay_dir")
    parser.add_argument("--base", default=DEFAULT_BASE)
    args = parser.parse_args()

    overlay = Path(args.overlay_dir)
    assert overlay.is_dir(), overlay
    names = read_pck_names(args.base)
    gd_files = sorted(SRC.rglob("*.gd"))
    assert gd_files, "no .gd sources"

    for gd in gd_files:
        rel = gd.relative_to(SRC).as_posix()
        key = rel + "c"
        gdc = overlay / (rel + "c")
        assert gdc.is_file(), f"missing {gdc}"
        with open(gdc, "rb") as f:
            head = f.read(8)
        assert head == GDSC_MAGIC, f"bad GDSC header in {gdc}: {head!r}"
        assert key in names, f"{key} not in base PCK index"
        print("OK", key)


if __name__ == "__main__":
    sys.exit(main())
