import functools
import hashlib
import http.server
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import zipfile
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
RELEASE = ROOT / "release"
EXE = RELEASE / "SPModLauncher.exe"
BASE = Path(r"D:\Standard Procedures\Standard_Procedures.pck.orig")
WORK = ROOT / "build" / "release_asset_test"

PCK = "Standard_Procedures.pck"
OVERLAY_ZIP = "overlay.zip"
MANIFEST = "manifest.json"
LAUNCHER = "SPModLauncher.exe"
ASSETS = (MANIFEST, OVERLAY_ZIP, PCK, LAUNCHER)
EXPECTED_OVERLAY = sorted(
    p.relative_to(ROOT / "src").with_suffix(".gdc").as_posix()
    for p in (ROOT / "src").rglob("*.gd")
)

PCK_ORIG = "Standard_Procedures.pck.orig"
STATE = "spmod_state.json"


class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def start_server(directory):
    handler = functools.partial(Handler, directory=str(directory))
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd, "http://127.0.0.1:{}".format(httpd.server_address[1])


def stop_server(httpd):
    if httpd is not None:
        httpd.shutdown()
        httpd.server_close()


def check_manifest():
    for name in ASSETS:
        assert (RELEASE / name).is_file(), "missing release/{}; run tools\\release.ps1".format(name)

    raw_manifest = (RELEASE / MANIFEST).read_bytes()
    assert not raw_manifest.startswith(b"\xef\xbb\xbf"), "manifest.json must be UTF-8 without BOM"
    manifest = json.loads(raw_manifest.decode("utf-8"))
    assert set(manifest) == {"version", "notes", "base", "pck", "overlay", "full"}, sorted(manifest)
    assert re.fullmatch(r"\d+\.\d+\.\d+", manifest["version"]), manifest["version"]
    assert isinstance(manifest["notes"], str), manifest["notes"]

    pck = RELEASE / PCK
    overlay_zip = RELEASE / OVERLAY_ZIP
    pck_sha = sha256_file(pck)
    overlay_sha = sha256_file(overlay_zip)

    base = manifest["base"]
    assert base["sha256"] == sha256_file(BASE), base
    assert base["size"] == BASE.stat().st_size, base

    assert manifest["pck"]["sha256"] == pck_sha, manifest["pck"]
    assert manifest["pck"]["size"] == pck.stat().st_size, manifest["pck"]
    assert manifest["full"]["url"] == "Standard_Procedures.pck", manifest["full"]
    assert manifest["full"]["sha256"] == pck_sha, manifest["full"]
    assert manifest["full"]["size"] == pck.stat().st_size, manifest["full"]

    overlay = manifest["overlay"]
    assert overlay["url"] == "overlay.zip", overlay
    assert overlay["sha256"] == overlay_sha, overlay
    assert overlay["size"] == overlay_zip.stat().st_size, overlay
    files = overlay["files"]
    assert isinstance(files, list) and files, files
    assert files == sorted(files), "overlay.files not sorted"
    assert files == EXPECTED_OVERLAY, (files, EXPECTED_OVERLAY)
    for name in files:
        assert name == name.replace("\\", "/") and not name.startswith("/"), name
        assert name not in (".", "..") and ".." not in name.split("/"), name

    with zipfile.ZipFile(overlay_zip) as zf:
        infos = zf.infolist()
        dirs = [i.filename for i in infos if i.is_dir() or i.filename.endswith("/")]
        assert not dirs, "directories in overlay.zip: {}".format(dirs)
        names = [i.filename for i in infos]
        assert len(names) == len(set(names)), "duplicate entries in overlay.zip"
        assert sorted(names) == files, (sorted(names), files)

    return manifest, pck_sha


def check_update(manifest, pck_sha):
    assert EXE.is_file(), EXE
    shutil.rmtree(WORK, ignore_errors=True)
    game = WORK / "game"
    game.mkdir(parents=True)
    os.link(BASE, game / PCK_ORIG)

    httpd, base_url = start_server(RELEASE)
    try:
        result = subprocess.run(
            [
                str(EXE),
                "--update-only",
                "--manifest",
                base_url + "/" + MANIFEST,
                "--game-dir",
                str(game),
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=900,
        )
        assert result.returncode == 0, (result.returncode, result.stdout, result.stderr)
        assert "UPDATE_OK mode=delta version={}".format(manifest["version"]) in result.stdout, result.stdout
        assert sha256_file(game / PCK) == pck_sha
        state = json.loads((game / STATE).read_text(encoding="utf-8-sig"))
        assert state["version"] == manifest["version"], state
        assert state["pck_sha256"] == pck_sha, state
    finally:
        stop_server(httpd)
        shutil.rmtree(WORK, ignore_errors=True)


def main():
    manifest, pck_sha = check_manifest()
    check_update(manifest, pck_sha)
    print("OK: release assets consistent, v{} installs from release/ (pck sha256 {})".format(manifest["version"], pck_sha))
    return 0


if __name__ == "__main__":
    sys.exit(main())
