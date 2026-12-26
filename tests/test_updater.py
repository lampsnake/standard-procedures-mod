import functools
import hashlib
import http.server
import json
import os
import shutil
import subprocess
import sys
import threading
import zipfile
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / "launcher" / "bin" / "SPModLauncher.exe"
BASE = Path(r"D:\Standard Procedures\Standard_Procedures.pck.orig")
OVERLAY = ROOT / "build" / "overlay"
WORK = ROOT / "build" / "updater_tests"
RELEASE = WORK / "release"

PCK = "Standard_Procedures.pck"
PCK_ORIG = "Standard_Procedures.pck.orig"
PCK_BAK = "Standard_Procedures.pck.modbak"
STATE = "spmod_state.json"

REQUESTS = []


class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):
        REQUESTS.append(self.path)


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


def case(name):
    path = WORK / name
    if path.exists():
        shutil.rmtree(path)
    path.mkdir(parents=True)
    return path


def make_zip(path, entries):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as zf:
        for src, name in entries:
            zf.write(src, name)


def run_update(game_dir, manifest_url):
    return subprocess.run(
        [
            str(EXE),
            "--update-only",
            "--manifest",
            manifest_url,
            "--game-dir",
            str(game_dir),
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        timeout=900,
    )


def run_clean(game_dir):
    return subprocess.run(
        [str(EXE), "--clean", "--game-dir", str(game_dir)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        timeout=120,
    )


def read_state(game_dir):
    return json.loads((game_dir / STATE).read_text(encoding="utf-8-sig"))


def build_release():
    shutil.rmtree(WORK, ignore_errors=True)
    RELEASE.mkdir(parents=True)

    full = RELEASE / PCK
    result = subprocess.run(
        [str(EXE), "--pack", str(BASE), str(OVERLAY), str(full)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    assert result.returncode == 0, result.stderr.decode(errors="replace")

    overlay_files = sorted(
        p.relative_to(OVERLAY).as_posix() for p in OVERLAY.rglob("*") if p.is_file()
    )
    assert overlay_files, "empty overlay"
    make_zip(
        RELEASE / "overlay.zip",
        [(OVERLAY / rel, rel) for rel in overlay_files],
    )

    # Broken overlay: an extra file that is not in overlay.files.
    extra = WORK / "extra.gdc"
    extra.write_bytes(b"extra")
    make_zip(
        RELEASE / "overlay_extra.zip",
        [(OVERLAY / rel, rel) for rel in overlay_files] + [(extra, "extra/hack.gdc")],
    )

    base_sha = sha256_file(BASE)
    pck_sha = sha256_file(full)

    # Simulates a different game version: same PCK layout, different content/hash.
    alt = bytearray(BASE.read_bytes())
    alt[200] ^= 0xFF
    (RELEASE / "alt_base.pck").write_bytes(bytes(alt))

    # Simulates an older mod version whose overlay changed an extra game script.
    old_overlay = WORK / "old_overlay"
    shutil.copytree(OVERLAY, old_overlay)
    (old_overlay / "human" / "arm_manager.gdc").write_bytes(b"old mod bytes")
    old_mod = RELEASE / "old_mod.pck"
    r = subprocess.run(
        [str(EXE), "--pack", str(BASE), str(old_overlay), str(old_mod)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    assert r.returncode == 0, r.stderr.decode(errors="replace")

    def manifest(overlay_name="overlay.zip", full_name=PCK, notes="Заметки релиза."):
        overlay_path = RELEASE / overlay_name
        # A missing asset keeps a dummy hash: that URL must never be fetched.
        overlay_sha = sha256_file(overlay_path) if overlay_path.exists() else "0" * 64
        overlay_size = overlay_path.stat().st_size if overlay_path.exists() else 0
        return {
            "version": "1.0.0",
            "notes": notes,
            "base": {"sha256": base_sha, "size": BASE.stat().st_size},
            "pck": {"sha256": pck_sha, "size": full.stat().st_size},
            "overlay": {
                "url": overlay_name,
                "sha256": overlay_sha,
                "size": overlay_size,
                "files": overlay_files,
            },
            "full": {
                "url": full_name,
                "sha256": pck_sha,
                "size": full.stat().st_size,
            },
        }

    def write(name, data):
        (RELEASE / name).write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")

    write("manifest.json", manifest())
    write("manifest_badfull.json", manifest(full_name="missing.pck"))
    write("manifest_badoverlay.json", manifest(overlay_name="missing-overlay.zip"))
    write("manifest_overlay_extra.json", manifest(overlay_name="overlay_extra.zip"))
    write("manifest_bothbad.json", manifest(overlay_name="missing-overlay.zip", full_name="missing.pck"))
    (RELEASE / "manifest_bad.json").write_text("{ this is not json ", encoding="utf-8")

    return {"base_sha": base_sha, "pck_sha": pck_sha}


def main():
    assert EXE.is_file(), "missing {}; run launcher\\build.ps1".format(EXE)
    assert BASE.is_file(), BASE
    assert OVERLAY.is_dir(), OVERLAY

    release = build_release()
    base_sha = release["base_sha"]
    pck_sha = release["pck_sha"]

    httpd, base_url = start_server(RELEASE)
    installed = None
    try:
        # 1. .pck.orig present, full.url broken -> delta, state written.
        d = case("1_orig_delta")
        os.link(BASE, d / PCK_ORIG)
        r = run_update(d, base_url + "/manifest_badfull.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=delta version=1.0.0" in r.stdout, r.stdout
        assert sha256_file(d / PCK) == pck_sha
        assert not (d / PCK_BAK).exists()
        state = read_state(d)
        assert state["version"] == "1.0.0", state
        assert state["pck_sha256"] == pck_sha, state

        # 4. Second run -> UP_TO_DATE, nothing but the manifest is fetched.
        before = len(REQUESTS)
        r = run_update(d, base_url + "/manifest_badfull.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UP_TO_DATE version=1.0.0" in r.stdout, r.stdout
        assert REQUESTS[before:] == ["/manifest_badfull.json"], REQUESTS[before:]
        installed = d / PCK

        # 4b. Game updated to another PCK version (same mod version): overlay rebases onto the
        # new game PCK, no full download, and the stale .orig backup is refreshed.
        alt_base = RELEASE / "alt_base.pck"
        alt_sha = sha256_file(alt_base)
        d15 = case("4b_game_update_rebase")
        shutil.copyfile(alt_base, d15 / PCK)
        shutil.copyfile(BASE, d15 / PCK_ORIG)
        (d15 / STATE).write_text(json.dumps({"version": "1.0.0", "pck_sha256": pck_sha}), encoding="utf-8")
        before = len(REQUESTS)
        r = run_update(d15, base_url + "/manifest_badfull.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=delta version=1.0.0" in r.stdout, r.stdout
        rebased_sha = sha256_file(d15 / PCK)
        assert rebased_sha not in (pck_sha, alt_sha)
        assert sha256_file(d15 / PCK_ORIG) == alt_sha
        assert read_state(d15)["pck_sha256"] == rebased_sha
        assert "/missing.pck" not in REQUESTS[before:], REQUESTS[before:]
        before = len(REQUESTS)
        r = run_update(d15, base_url + "/manifest_badfull.json")
        assert r.returncode == 0 and "UP_TO_DATE version=1.0.0" in r.stdout, (r.returncode, r.stdout, r.stderr)
        assert REQUESTS[before:] == ["/manifest_badfull.json"], REQUESTS[before:]
        shutil.rmtree(d15)

        # 4c. Mod update drops an obsolete overlay file: our mod is installed (state matches),
        # so the update is built from the clean .orig and the removed change disappears.
        old_mod = RELEASE / "old_mod.pck"
        old_sha = sha256_file(old_mod)
        d16 = case("4c_mod_update_drops_old_overlay_file")
        shutil.copyfile(old_mod, d16 / PCK)
        shutil.copyfile(BASE, d16 / PCK_ORIG)
        (d16 / STATE).write_text(json.dumps({"version": "0.9.0", "pck_sha256": old_sha}), encoding="utf-8")
        r = run_update(d16, base_url + "/manifest_badfull.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=delta version=1.0.0" in r.stdout, r.stdout
        assert sha256_file(d16 / PCK) == pck_sha, "obsolete overlay change survived the update"
        assert sha256_file(d16 / PCK_ORIG) == base_sha
        assert read_state(d16)["pck_sha256"] == pck_sha
        shutil.rmtree(d16)

        # 4d. Installed version is newer than the published one: no downgrade.
        d17 = case("4d_no_downgrade")
        shutil.copyfile(RELEASE / PCK, d17 / PCK)
        (d17 / STATE).write_text(json.dumps({"version": "1.0.1", "pck_sha256": pck_sha}), encoding="utf-8")
        before = len(REQUESTS)
        r = run_update(d17, base_url + "/manifest_badfull.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UP_TO_DATE version=1.0.1" in r.stdout, r.stdout
        assert read_state(d17)["version"] == "1.0.1"
        assert sha256_file(d17 / PCK) == pck_sha
        assert REQUESTS[before:] == ["/manifest_badfull.json"], REQUESTS[before:]
        shutil.rmtree(d17)

        # 2. No .pck.orig, installed .pck is the pristine base -> .pck.orig created, delta.
        d2 = case("2_installed_is_base")
        os.link(BASE, d2 / PCK)
        r = run_update(d2, base_url + "/manifest.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=delta version=1.0.0" in r.stdout, r.stdout
        assert (d2 / PCK_ORIG).is_file()
        assert sha256_file(d2 / PCK_ORIG) == base_sha
        assert sha256_file(d2 / PCK) == pck_sha
        assert read_state(d2)["pck_sha256"] == pck_sha
        shutil.rmtree(d2)

        # 3. No usable base, overlay.url broken -> full; old mods/debug files cleaned, no .modbak.
        d3 = case("3_no_base_full")
        (d3 / PCK).write_bytes(b"old unrelated pck")
        (d3 / "mods" / "MorePlayers").mkdir(parents=True)
        (d3 / "mods" / "MorePlayers" / "mod.gd").write_text("x", encoding="utf-8")
        (d3 / "override.cfg").write_text("[autoload]\n", encoding="utf-8")
        (d3 / PCK_BAK).write_bytes(b"old backup")
        (d3 / STATE).write_text("{}", encoding="utf-8")
        (d3 / (PCK + ".new")).write_bytes(b"stale")
        r = run_update(d3, base_url + "/manifest_badoverlay.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=full version=1.0.0" in r.stdout, r.stdout
        assert sha256_file(d3 / PCK) == pck_sha
        assert not (d3 / PCK_BAK).exists()
        assert not (d3 / "mods").exists()
        assert not (d3 / "override.cfg").exists()
        assert not (d3 / (PCK + ".new")).exists()
        assert not (d3 / PCK_ORIG).exists()
        assert read_state(d3)["pck_sha256"] == pck_sha
        shutil.rmtree(d3)

        # 8. --clean removes old mods + installed pck (with .orig present), keeps .pck.orig.
        d11 = case("8_clean")
        os.link(BASE, d11 / PCK_ORIG)
        (d11 / PCK).write_bytes(b"old mod pck")
        (d11 / "mods").mkdir()
        (d11 / "mods" / "mod.gd").write_text("x", encoding="utf-8")
        (d11 / "override.cfg").write_text("x", encoding="utf-8")
        (d11 / PCK_BAK).write_bytes(b"x")
        (d11 / STATE).write_text("{}", encoding="utf-8")
        (d11 / (PCK + ".new")).write_bytes(b"x")
        r = run_clean(d11)
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert r.stdout.strip() == "CLEAN_OK", r.stdout
        assert (d11 / PCK_ORIG).is_file() and sha256_file(d11 / PCK_ORIG) == base_sha
        for leftover in [PCK, PCK_BAK, STATE, PCK + ".new", "mods", "override.cfg"]:
            assert not (d11 / leftover).exists(), leftover
        r = run_update(d11, base_url + "/manifest.json")
        assert r.returncode == 0 and "UPDATE_OK mode=delta version=1.0.0" in r.stdout, (r.returncode, r.stdout, r.stderr)
        assert sha256_file(d11 / PCK) == pck_sha
        shutil.rmtree(d11)

        # 8b. --clean without .pck.orig keeps installed pck (it may be the delta base).
        d12 = case("8b_clean_no_orig")
        (d12 / PCK).write_bytes(b"keep me")
        (d12 / "override.cfg").write_text("x", encoding="utf-8")
        r = run_clean(d12)
        assert r.returncode == 0 and r.stdout.strip() == "CLEAN_OK", (r.returncode, r.stdout, r.stderr)
        assert (d12 / PCK).read_bytes() == b"keep me"
        assert not (d12 / "override.cfg").exists()
        shutil.rmtree(d12)

        # 9. Failed delta + failed full: active .pck and old mods stay untouched.
        d13 = case("9_failed_preserves_pck")
        os.link(BASE, d13 / PCK_ORIG)
        (d13 / PCK).write_bytes(b"working old pck")
        (d13 / "mods").mkdir()
        (d13 / "mods" / "keep.gd").write_text("x", encoding="utf-8")
        r = run_update(d13, base_url + "/manifest_bothbad.json")
        assert r.returncode == 1 and r.stdout.startswith("UPDATE_FAIL "), (r.returncode, r.stdout, r.stderr)
        assert (d13 / PCK).read_bytes() == b"working old pck"
        assert (d13 / "mods" / "keep.gd").exists()
        assert not (d13 / STATE).exists()
        shutil.rmtree(d13)

        # 10. Wrong directory (no exe/pck/orig): neither --clean nor update deletes anything.
        d14 = case("10_wrong_dir")
        (d14 / "mods").mkdir()
        (d14 / "mods" / "keep.gd").write_text("x", encoding="utf-8")
        (d14 / "override.cfg").write_text("x", encoding="utf-8")
        r = run_clean(d14)
        assert r.returncode == 1 and r.stdout.startswith("CLEAN_FAIL "), (r.returncode, r.stdout, r.stderr)
        r = run_update(d14, base_url + "/manifest.json")
        assert r.returncode == 1 and r.stdout.startswith("UPDATE_FAIL "), (r.returncode, r.stdout, r.stderr)
        assert (d14 / "mods" / "keep.gd").exists()
        assert (d14 / "override.cfg").exists()
        shutil.rmtree(d14)

        # 5. Broken overlay (extra file) -> full fallback.
        d5 = case("5_bad_overlay")
        os.link(BASE, d5 / PCK_ORIG)
        r = run_update(d5, base_url + "/manifest_overlay_extra.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=full version=1.0.0" in r.stdout, r.stdout
        assert sha256_file(d5 / PCK) == pck_sha
        shutil.rmtree(d5)

        # 6a. Manifest returns 404, game installed -> LAUNCH_EXISTING.
        d6 = case("6a_404_installed")
        os.link(installed, d6 / PCK)
        r = run_update(d6, base_url + "/no-such-manifest.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "LAUNCH_EXISTING" in r.stdout, r.stdout
        shutil.rmtree(d6)

        # 6b. Server down, game installed -> LAUNCH_EXISTING exit 0.
        stop_server(httpd)
        httpd = None
        d7 = case("6b_offline_installed")
        os.link(installed, d7 / PCK)
        r = run_update(d7, base_url + "/manifest.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "LAUNCH_EXISTING" in r.stdout, r.stdout
        shutil.rmtree(d7)

        # 6c. Server down, no .pck -> UPDATE_FAIL exit 1.
        d8 = case("6c_offline_missing")
        r = run_update(d8, base_url + "/manifest.json")
        assert r.returncode == 1, (r.returncode, r.stdout, r.stderr)
        assert r.stdout.startswith("UPDATE_FAIL "), r.stdout
        shutil.rmtree(d8)
    finally:
        stop_server(httpd)

    # 7. Absolute URLs with empty notes work; broken JSON fails without touching .pck.
    httpd, base_url = start_server(RELEASE)
    try:
        data = json.loads((RELEASE / "manifest.json").read_text(encoding="utf-8"))
        data["notes"] = ""
        data["overlay"]["url"] = base_url + "/overlay.zip"
        data["full"]["url"] = base_url + "/" + PCK
        (RELEASE / "manifest_abs.json").write_text(
            json.dumps(data, ensure_ascii=False), encoding="utf-8"
        )

        d9 = case("7_absolute_urls")
        os.link(BASE, d9 / PCK_ORIG)
        r = run_update(d9, base_url + "/manifest_abs.json")
        assert r.returncode == 0, (r.returncode, r.stdout, r.stderr)
        assert "UPDATE_OK mode=delta version=1.0.0" in r.stdout, r.stdout
        assert sha256_file(d9 / PCK) == pck_sha
        shutil.rmtree(d9)

        d10 = case("7_bad_json")
        os.link(installed, d10 / PCK)
        r = run_update(d10, base_url + "/manifest_bad.json")
        assert r.returncode == 1, (r.returncode, r.stdout, r.stderr)
        assert r.stdout.startswith("UPDATE_FAIL "), r.stdout
        assert sha256_file(d10 / PCK) == pck_sha, "broken manifest must not touch .pck"
        assert not (d10 / STATE).exists()
        shutil.rmtree(d10)
    finally:
        stop_server(httpd)

    shutil.rmtree(WORK, ignore_errors=True)
    print("OK: updater delta/full/offline scenarios pass (pck sha256 {})".format(pck_sha))
    return 0


if __name__ == "__main__":
    sys.exit(main())
