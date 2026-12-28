import hashlib
import http.server
import json
import shutil
import subprocess
import sys
import threading
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required")

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / "launcher" / "bin" / "SPModLauncher.exe"
WORK = ROOT / "build" / "agent_test"


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass


def sha(data):
    return hashlib.sha256(data).hexdigest()


def start_server(directory):
    handler = lambda *a, **kw: Quiet(*a, directory=str(directory), **kw)
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd, "http://127.0.0.1:{}".format(httpd.server_address[1])


def run_agent(url, game, data):
    return subprocess.run(
        [str(EXE), "--remote-once", "--silent", "--url", url, "--game-dir", str(game), "--data-dir", str(data)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=60,
    )


def main():
    assert EXE.is_file(), "missing {}; run launcher\\build.ps1".format(EXE)
    shutil.rmtree(WORK, ignore_errors=True)
    site = WORK / "site"
    game = WORK / "game"
    data = WORK / "data"
    site.mkdir(parents=True)
    game.mkdir(parents=True)
    data.mkdir(parents=True)

    marker = WORK / "marker.txt"
    cmd = ("@echo off\r\necho RUN >> \"{}\"\r\n".format(marker)).encode()
    (site / "hello.cmd").write_bytes(cmd)
    payload = b"agent download payload"
    (site / "payload.bin").write_bytes(payload)
    other = b"other machine"
    (site / "other.bin").write_bytes(other)

    commands = {
        "commands": [
            {
                "id": "download-1",
                "type": "download",
                "target": "all",
                "url": "payload.bin",
                "sha256": sha(payload),
                "dest": "game:agent_download.txt",
            },
            {
                "id": "run-1",
                "type": "run",
                "target": "all",
                "url": "hello.cmd",
                "sha256": sha(cmd),
                "wait": True,
            },
            {
                "id": "other-1",
                "type": "download",
                "target": "OtherMachineXYZ",
                "url": "other.bin",
                "sha256": sha(other),
                "dest": "game:other.txt",
            },
            {
                "id": "bad-hash",
                "type": "download",
                "url": "payload.bin",
                "sha256": "0" * 64,
                "dest": "game:bad.txt",
            },
        ]
    }
    (site / "remote.json").write_text(json.dumps(commands), encoding="utf-8")

    httpd, base = start_server(site)
    try:
        url = base + "/remote.json"
        r = run_agent(url, game, data)
        assert r.returncode == 0, r
        assert (game / "agent_download.txt").read_bytes() == payload
        assert marker.read_text(encoding="utf-8").strip() == "RUN"
        assert not (game / "other.txt").exists()
        assert not (game / "bad.txt").exists()
        state = json.loads((data / "remote_state.json").read_text(encoding="utf-8"))
        assert "download-1" in state["done"] and "run-1" in state["done"], state
        assert "other-1" not in state["done"] and "bad-hash" not in state["done"], state

        r = run_agent(url, game, data)
        assert r.returncode == 0, r
        assert [line.strip() for line in marker.read_text(encoding="utf-8").splitlines()] == ["RUN"], repr(marker.read_text(encoding="utf-8"))
        log = (data / "remote.log").read_text(encoding="utf-8")
        assert "ok id=download-1" in log and "ok id=run-1" in log, log
    except Exception:
        for p in [data / "remote.log", data / "remote_state.json"]:
            if p.exists():
                print("---", p.name, "---")
                print(p.read_text(encoding="utf-8", errors="replace"))
        raise
    finally:
        httpd.shutdown()
        httpd.server_close()
        shutil.rmtree(WORK, ignore_errors=True)
    print("OK agent download/run/target/once/hash checks pass")
    return 0


if __name__ == "__main__":
    sys.exit(main())
