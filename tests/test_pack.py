import hashlib
import os
import shutil
import struct
import subprocess
import sys
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / "launcher" / "bin" / "SPModLauncher.exe"
BASE = Path(r"D:\Standard Procedures\Standard_Procedures.pck.orig")
OVERLAY = ROOT / "build" / "overlay"
OUT_A = ROOT / "build" / "test_pack_a.pck"
OUT_B = ROOT / "build" / "test_pack_b.pck"
BAD_OVERLAY = ROOT / "build" / "test_pack_bad_overlay"


def read_pck(path):
    with open(path, "rb") as f:
        magic, version, major, minor, patch, flags, base, index = struct.unpack(
            "<4s5I2Q", f.read(40)
        )
        assert magic == b"GDPC", magic
        assert version == 4, version
        assert index <= os.path.getsize(path), (index, os.path.getsize(path))
        f.seek(index)
        (count,) = struct.unpack("<I", f.read(4))
        entries = []
        for _ in range(count):
            (name_len,) = struct.unpack("<I", f.read(4))
            assert name_len > 0
            raw = f.read(name_len)
            assert len(raw) == name_len
            name = raw.rstrip(b"\x00").decode()
            offset, length, md5, entry_flags = struct.unpack("<QQ16sI", f.read(36))
            entries.append(
                {
                    "name": name,
                    "name_len": name_len,
                    "offset": offset,
                    "length": length,
                    "md5": md5,
                    "flags": entry_flags,
                }
            )
        index_end = f.tell()
        f.seek(0)
        data = f.read()
    header = {
        "version": version,
        "major": major,
        "minor": minor,
        "patch": patch,
        "flags": flags,
        "base": base,
        "index": index,
    }
    return header, entries, index_end, data


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def run_pack(base, overlay, out):
    out.unlink(missing_ok=True)
    result = subprocess.run(
        [str(EXE), "--pack", str(base), str(overlay), str(out)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    return result


def main():
    assert EXE.is_file(), f"missing {EXE}; run launcher\\build.ps1"
    assert BASE.is_file(), BASE
    assert OVERLAY.is_dir(), OVERLAY
    overlay_files = sorted(p for p in OVERLAY.rglob("*") if p.is_file())
    assert overlay_files, "empty overlay"

    base_header, base_entries, base_index_end, _ = read_pck(BASE)
    assert base_index_end == BASE.stat().st_size, "base index is not at EOF"

    for out in (OUT_A, OUT_B):
        result = run_pack(BASE, OVERLAY, out)
        assert result.returncode == 0, (result.returncode, result.stderr.decode(errors="replace"))
        assert out.is_file(), out

    assert sha256_file(OUT_A) == sha256_file(OUT_B), "packer is not deterministic"

    header, entries, index_end, out_data = read_pck(OUT_A)
    for key in ("version", "major", "minor", "patch", "flags"):
        assert header[key] == base_header[key], (key, header[key], base_header[key])
    assert header["base"] == 128, header["base"]
    assert header["index"] > header["base"], header["index"]
    assert index_end == OUT_A.stat().st_size, "index is not at EOF"
    assert out_data[:40] == struct.pack(
        "<4s5I2Q",
        b"GDPC",
        header["version"],
        header["major"],
        header["minor"],
        header["patch"],
        header["flags"],
        128,
        header["index"],
    )
    assert out_data[40 : header["base"]] == b"\x00" * (header["base"] - 40)

    assert len(entries) == len(base_entries), (len(entries), len(base_entries))
    for got, orig in zip(entries, base_entries):
        assert got["name"] == orig["name"], (got["name"], orig["name"])
        assert got["flags"] == orig["flags"], (got["name"], got["flags"], orig["flags"])
        start = header["base"] + got["offset"]
        end = start + got["length"]
        assert header["base"] <= start <= end <= header["index"], (got["name"], start, end)
        assert hashlib.md5(out_data[start:end]).digest() == got["md5"], got["name"]

    overlay_map = {}
    for path in overlay_files:
        rel = path.relative_to(OVERLAY).as_posix()
        overlay_map[rel] = path.read_bytes()

    out_by_name = {e["name"]: e for e in entries}
    for rel, content in overlay_map.items():
        assert rel in out_by_name, f"overlay file {rel} missing from output PCK"
        entry = out_by_name[rel]
        start = header["base"] + entry["offset"]
        assert out_data[start : start + entry["length"]] == content, rel
        assert hashlib.md5(content).digest() == entry["md5"], rel

    unchanged = 0
    for got, orig in zip(entries, base_entries):
        if got["name"] in overlay_map:
            continue
        assert got["md5"] == orig["md5"], got["name"]
        assert got["length"] == orig["length"], got["name"]
        unchanged += 1
    assert unchanged == len(entries) - len(overlay_map)

    # A file that is not in the base PCK must fail the packer.
    shutil.rmtree(BAD_OVERLAY, ignore_errors=True)
    (BAD_OVERLAY / "does").mkdir(parents=True)
    (BAD_OVERLAY / "does" / "not_exist.gdc").write_bytes(b"x")
    result = run_pack(BASE, BAD_OVERLAY, OUT_A)
    assert result.returncode != 0, "packer accepted an overlay file missing from base"
    shutil.rmtree(BAD_OVERLAY, ignore_errors=True)

    print(
        "OK: {} entries, {} replaced, deterministic sha256 {}".format(
            len(entries), len(overlay_map), sha256_file(OUT_B)
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
