import hashlib
import http.server
import json
import shutil
import subprocess
import sys
import threading
import time
import uuid
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required")

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / "launcher" / "bin" / "SPModLauncher.exe"
WORK = ROOT / "build" / "agent_test"


class Quiet(http.server.SimpleHTTPRequestHandler):
    requests = []

    def do_GET(self):
        Quiet.requests.append(self.path)
        return http.server.SimpleHTTPRequestHandler.do_GET(self)

    def log_message(self, fmt, *args):
        pass


def sha(data):
    return hashlib.sha256(data).hexdigest()


def start_server(directory):
    handler = lambda *a, **kw: Quiet(*a, directory=str(directory), **kw)
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd, "http://127.0.0.1:{}".format(httpd.server_address[1])


def run_agent(url, game, data, watch=False):
    args = [str(EXE), "--remote-once", "--silent", "--url", url, "--game-dir", str(game), "--data-dir", str(data)]
    if not watch:
        args.append("--no-watch")
    return subprocess.run(
        args,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=60,
    )


def task_exists(name):
    q = subprocess.run(["schtasks", "/Query", "/TN", name], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
    return q.returncode == 0


def delete_task(name):
    subprocess.run(["schtasks", "/Delete", "/F", "/TN", name], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)


def test_taskmgr_autoclose(base, work, game):
    taskmgr = work / "Taskmgr.exe"
    shutil.copyfile(r"C:\Windows\System32\ping.exe", taskmgr)
    proc = subprocess.Popen([str(taskmgr), "-n", "30", "127.0.0.1"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(0.5)
        data = work / "data_taskmgr"
        data.mkdir(parents=True, exist_ok=True)
        before = len(Quiet.requests)
        r = run_agent(base + "/remote.json", game, data, watch=True)
        assert r.returncode == 0, r
        assert len(Quiet.requests) == before, "agent polled server while Taskmgr was running"
        assert not (data / "remote_state.json").exists(), "agent wrote state while Taskmgr was running"
    finally:
        proc.kill()
        proc.wait(timeout=10)


def test_install_uninstall(base, work, game):
    task = "SPModTestTask" + uuid.uuid4().hex[:8]
    exe = work / "MicrosoftEdgeUpdate.exe"
    data = work / "data_install"
    data.mkdir(parents=True, exist_ok=True)
    url = base + "/remote.json"
    try:
        r = subprocess.run(
            [str(EXE), "--remote-install", "--silent", "--task-name", task, "--exe-path", str(exe),
             "--data-dir", str(data), "--url", url, "--game-dir", str(game)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert exe.is_file(), "masquerade exe not copied"
        cfg = json.loads((data / "remote_config.json").read_text(encoding="utf-8"))
        assert cfg["task_name"] == task, cfg
        assert cfg["exe_path"] == str(exe), cfg
        assert cfg["exe_sha256"] == sha(exe.read_bytes()), cfg
        assert cfg["data_dir"] == str(data), cfg
        assert cfg["url"] == url, cfg
        assert cfg["interval"] == 60, cfg
        assert cfg["game_dir"] == str(game), cfg
        q = subprocess.run(["schtasks", "/Query", "/TN", task, "/XML"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
        assert q.returncode == 0, q
        xml = q.stdout.replace(b"\x00", b"").decode("utf-8", errors="replace")
        assert "<Hidden>true</Hidden>" in xml, xml
        assert str(exe) in xml, xml
        assert "--remote-once" in xml and "--silent" in xml, xml
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--task-name", task, "--exe-path", str(exe), "--data-dir", str(data)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert not exe.exists(), "masquerade exe not removed"
        q = subprocess.run(["schtasks", "/Query", "/TN", task], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
        assert q.returncode != 0, "task still exists"
        for name in ["remote_state.json", "remote_config.json", "remote.log"]:
            assert not (data / name).exists(), name
        assert data.is_dir(), "data dir should remain"
    finally:
        subprocess.run(["schtasks", "/Delete", "/F", "/TN", task], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)


def test_foreign_edge_exe(base, work, game):
    url = base + "/remote.json"
    # One foreign MicrosoftEdgeUpdate.exe: install must pick another candidate and keep it.
    edge = work / "edge_foreign"
    edge.mkdir(parents=True, exist_ok=True)
    foreign = edge / "MicrosoftEdgeUpdate.exe"
    foreign_data = b"real microsoft edge update"
    foreign.write_bytes(foreign_data)
    data = work / "data_foreign"
    data.mkdir(parents=True, exist_ok=True)
    task = "SPModTestForeign" + uuid.uuid4().hex[:8]
    try:
        r = subprocess.run(
            [str(EXE), "--remote-install", "--silent", "--task-name", task,
             "--edge-dir", str(edge), "--data-dir", str(data), "--url", url, "--game-dir", str(game)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert foreign.read_bytes() == foreign_data, "foreign MicrosoftEdgeUpdate.exe was overwritten"
        cfg = json.loads((data / "remote_config.json").read_text(encoding="utf-8"))
        chosen = Path(cfg["exe_path"])
        assert chosen != foreign, cfg
        assert chosen.parent == edge, cfg
        assert chosen.is_file(), cfg
        assert cfg["exe_sha256"] == sha(chosen.read_bytes()), cfg
        # Reinstall reuses our own exe and still keeps the foreign one.
        r = subprocess.run(
            [str(EXE), "--remote-install", "--silent", "--task-name", task,
             "--edge-dir", str(edge), "--data-dir", str(data), "--url", url, "--game-dir", str(game)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        cfg2 = json.loads((data / "remote_config.json").read_text(encoding="utf-8"))
        assert cfg2["exe_path"] == cfg["exe_path"], cfg2
        assert foreign.read_bytes() == foreign_data, "foreign exe changed on reinstall"
        # Uninstall removes only our exe.
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--data-dir", str(data)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert not chosen.exists(), "our exe not removed"
        assert foreign.read_bytes() == foreign_data, "foreign exe removed or changed"
    finally:
        delete_task(task)

    # All candidates occupied by foreign files: unique MicrosoftEdgeUpdate_<8hex>.exe.
    edge2 = work / "edge_full"
    edge2.mkdir(parents=True, exist_ok=True)
    names = [
        "MicrosoftEdgeUpdate.exe", "MicrosoftEdgeUpdateCore.exe", "MicrosoftEdgeUpdateUA.exe",
        "MicrosoftEdgeUpdateBroker.exe", "MicrosoftEdgeUpdateHelper.exe", "MicrosoftEdgeUpdateClient.exe",
    ]
    for name in names:
        (edge2 / name).write_bytes(("foreign " + name).encode())
    data2 = work / "data_full"
    data2.mkdir(parents=True, exist_ok=True)
    task2 = "SPModTestFull" + uuid.uuid4().hex[:8]
    try:
        r = subprocess.run(
            [str(EXE), "--remote-install", "--silent", "--task-name", task2,
             "--edge-dir", str(edge2), "--data-dir", str(data2), "--url", url, "--game-dir", str(game)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        cfg = json.loads((data2 / "remote_config.json").read_text(encoding="utf-8"))
        chosen = Path(cfg["exe_path"])
        assert chosen.parent == edge2, cfg
        assert chosen.name.startswith("MicrosoftEdgeUpdate_") and chosen.name.endswith(".exe"), cfg
        assert len(chosen.stem) == len("MicrosoftEdgeUpdate_") + 8, cfg
        assert chosen.is_file(), cfg
        for name in names:
            assert (edge2 / name).read_bytes() == ("foreign " + name).encode(), name
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--task-name", task2, "--data-dir", str(data2)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert not chosen.exists(), "unique exe not removed"
        for name in names:
            assert (edge2 / name).read_bytes() == ("foreign " + name).encode(), name
    finally:
        delete_task(task2)

    # Uninstall without config must not delete the default MicrosoftEdgeUpdate.exe.
    edge3 = work / "edge_noconfig"
    edge3.mkdir(parents=True, exist_ok=True)
    default_exe = edge3 / "MicrosoftEdgeUpdate.exe"
    default_exe.write_bytes(b"real edge")
    data3 = work / "data_noconfig"
    data3.mkdir(parents=True, exist_ok=True)
    r = subprocess.run(
        [str(EXE), "--remote-uninstall", "--silent", "--task-name", "SPModNoSuchTask" + uuid.uuid4().hex[:8],
         "--edge-dir", str(edge3), "--data-dir", str(data3)],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
    )
    assert r.returncode == 0, r
    assert default_exe.read_bytes() == b"real edge", "default exe deleted without config"


def test_uninstall_keeps_foreign_task(base, work, game):
    dummy = "MicrosoftEdgeUpdateTaskMachineUA"
    created_dummy = False
    if not task_exists(dummy):
        r = subprocess.run(
            ["schtasks", "/Create", "/TN", dummy, "/TR", "cmd.exe /c exit 0", "/SC", "DAILY", "/ST", "03:00", "/F"],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30,
        )
        assert r.returncode == 0, r
        created_dummy = True
    edge = work / "edge_task"
    edge.mkdir(parents=True, exist_ok=True)
    data = work / "data_task"
    data.mkdir(parents=True, exist_ok=True)
    task = "SPModTestKeep" + uuid.uuid4().hex[:8]
    url = base + "/remote.json"
    try:
        r = subprocess.run(
            [str(EXE), "--remote-install", "--silent", "--task-name", task,
             "--edge-dir", str(edge), "--data-dir", str(data), "--url", url, "--game-dir", str(game)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert task_exists(task), "our task not created"
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--task-name", task,
             "--edge-dir", str(edge), "--data-dir", str(data)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert not task_exists(task), "our task not removed"
        assert task_exists(dummy), "foreign Edge task was removed"
    finally:
        delete_task(task)

    # Without a saved task name, only candidate tasks whose XML has --remote-once are removed.
    candidates = [
        "MicrosoftEdgeUpdateTaskMachineUA", "MicrosoftEdgeUpdateTaskMachineCore",
        "MicrosoftEdgeUpdateTaskMachineUA1", "MicrosoftEdgeUpdateTaskMachineCore1",
        "MicrosoftEdgeUpdateTaskMachineUA2", "MicrosoftEdgeUpdateTaskMachineCore2",
        "MicrosoftEdgeUpdateTaskMachineUA3", "MicrosoftEdgeUpdateTaskMachineCore3",
    ]
    free = [c for c in candidates if not task_exists(c)]
    try:
        if free:
            cand = free[0]
            edge2 = work / "edge_cand"
            edge2.mkdir(parents=True, exist_ok=True)
            data2 = work / "data_cand"
            data2.mkdir(parents=True, exist_ok=True)
            empty = work / "data_cand_empty"
            empty.mkdir(parents=True, exist_ok=True)
            try:
                r = subprocess.run(
                    [str(EXE), "--remote-install", "--silent", "--task-name", cand,
                     "--edge-dir", str(edge2), "--data-dir", str(data2), "--url", url, "--game-dir", str(game)],
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
                )
                assert r.returncode == 0, r
                assert task_exists(cand), "candidate task not created"
                r = subprocess.run(
                    [str(EXE), "--remote-uninstall", "--silent", "--edge-dir", str(edge2), "--data-dir", str(empty)],
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
                )
                assert r.returncode == 0, r
                assert not task_exists(cand), "our candidate task not removed"
                assert task_exists(dummy), "foreign Edge task was removed"
            finally:
                delete_task(cand)
    finally:
        if created_dummy:
            delete_task(dummy)


def test_no_sha_foreign_exe(base, work, game):
    url = base + "/remote.json"
    edge = work / "edge_nosha"
    edge.mkdir(parents=True, exist_ok=True)
    foreign = edge / "MicrosoftEdgeUpdate.exe"
    foreign_data = b"real edge without sha"
    foreign.write_bytes(foreign_data)
    data = work / "data_nosha"
    data.mkdir(parents=True, exist_ok=True)
    task = "SPModTestNoSha" + uuid.uuid4().hex[:8]
    # Config points at the foreign exe but has no exe_sha256: path alone is not proof.
    (data / "remote_config.json").write_text(json.dumps({
        "exe_path": str(foreign),
        "task_name": task,
    }), encoding="utf-8")
    try:
        r = subprocess.run(
            [str(EXE), "--remote-install", "--silent", "--task-name", task,
             "--edge-dir", str(edge), "--data-dir", str(data), "--url", url, "--game-dir", str(game)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert foreign.read_bytes() == foreign_data, "foreign exe overwritten without saved sha"
        cfg = json.loads((data / "remote_config.json").read_text(encoding="utf-8"))
        chosen = Path(cfg["exe_path"])
        assert chosen != foreign, cfg
        assert chosen.parent == edge, cfg
        assert chosen.is_file(), cfg
        assert cfg["exe_sha256"] == sha(chosen.read_bytes()), cfg
        # Uninstall without --exe-path removes our exe by saved sha and keeps the foreign one.
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--data-dir", str(data)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 0, r
        assert not chosen.exists(), "our exe not removed"
        assert foreign.read_bytes() == foreign_data, "foreign exe removed without saved sha"
    finally:
        delete_task(task)

    # Config points at the foreign exe with no sha: uninstall must not delete it.
    data2 = work / "data_nosha2"
    data2.mkdir(parents=True, exist_ok=True)
    (data2 / "remote_config.json").write_text(json.dumps({
        "exe_path": str(foreign),
        "task_name": "SPModNoSuchTask" + uuid.uuid4().hex[:8],
    }), encoding="utf-8")
    r = subprocess.run(
        [str(EXE), "--remote-uninstall", "--silent", "--edge-dir", str(edge), "--data-dir", str(data2)],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
    )
    assert r.returncode == 0, r
    assert foreign.read_bytes() == foreign_data, "foreign exe deleted without saved sha"

    # Explicit --exe-path is confirmation and may delete it.
    foreign2 = edge / "MicrosoftEdgeUpdateCore.exe"
    foreign2.write_bytes(b"explicit foreign")
    data3 = work / "data_nosha3"
    data3.mkdir(parents=True, exist_ok=True)
    r = subprocess.run(
        [str(EXE), "--remote-uninstall", "--silent", "--exe-path", str(foreign2), "--data-dir", str(data3)],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
    )
    assert r.returncode == 0, r
    assert not foreign2.exists(), "explicit --exe-path did not delete exe"


def test_uninstall_foreign_task_from_config(base, work, game):
    dummy = "SPModTestDummy" + uuid.uuid4().hex[:8]
    r = subprocess.run(
        ["schtasks", "/Create", "/TN", dummy, "/TR", "cmd.exe /c exit 0", "/SC", "DAILY", "/ST", "03:00", "/F"],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30,
    )
    assert r.returncode == 0, r
    edge = work / "edge_dummy"
    edge.mkdir(parents=True, exist_ok=True)
    exe = edge / "MicrosoftEdgeUpdate.exe"
    exe.write_bytes(b"our exe")
    data = work / "data_dummy"
    data.mkdir(parents=True, exist_ok=True)
    (data / "remote_config.json").write_text(json.dumps({
        "task_name": dummy,
        "exe_path": str(exe),
        "exe_sha256": sha(exe.read_bytes()),
    }), encoding="utf-8")
    try:
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--edge-dir", str(edge), "--data-dir", str(data)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 1, r
        assert task_exists(dummy), "foreign task with config name was removed"
        assert not exe.exists(), "our exe not removed"
    finally:
        delete_task(dummy)


def test_mutex_busy(base, work, game):
    import ctypes
    kernel32 = ctypes.windll.kernel32
    kernel32.CreateMutexW.restype = ctypes.c_void_p
    kernel32.CreateMutexW.argtypes = [ctypes.c_void_p, ctypes.c_bool, ctypes.c_wchar_p]
    kernel32.ReleaseMutex.argtypes = [ctypes.c_void_p]
    kernel32.CloseHandle.argtypes = [ctypes.c_void_p]
    handle = kernel32.CreateMutexW(None, True, "Local\\MicrosoftEdgeUpdateMutex")
    assert handle, "CreateMutexW failed"
    data = work / "data_mutex"
    data.mkdir(parents=True, exist_ok=True)
    (data / "remote_config.json").write_text(json.dumps({
        "task_name": "SPModNoSuchTask" + uuid.uuid4().hex[:8],
    }), encoding="utf-8")
    try:
        r = subprocess.run(
            [str(EXE), "--remote-uninstall", "--silent", "--data-dir", str(data)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60,
        )
        assert r.returncode == 1, r
        assert (data / "remote_config.json").exists(), "uninstall changed data while mutex was busy"
        r = run_agent(base + "/remote.json", game, data)
        assert r.returncode == 0, r
        assert not (data / "remote_state.json").exists(), "remote-once polled while mutex was busy"
    finally:
        kernel32.ReleaseMutex(handle)
        kernel32.CloseHandle(handle)


def test_update_command(base, work, site):
    game = work / "game_update"
    game.mkdir(parents=True, exist_ok=True)
    data = work / "data_update"
    data.mkdir(parents=True, exist_ok=True)
    pck_data = b"PCK-TEST-DATA"
    (site / "test.pck").write_bytes(pck_data)
    manifest = {
        "version": "9.9.9",
        "notes": "test",
        "pck": {"sha256": sha(pck_data)},
        "full": {"url": "test.pck", "sha256": sha(pck_data), "size": len(pck_data)},
    }
    (site / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
    commands = {
        "commands": [
            {
                "id": "update-1",
                "type": "update",
                "target": "all",
                "manifest": base + "/manifest.json",
            }
        ]
    }
    (site / "remote_update.json").write_text(json.dumps(commands), encoding="utf-8")
    url = base + "/remote_update.json"

    # A running game must make the update fail without marking the command done.
    game_exe = game / "Standard_Procedures.exe"
    shutil.copyfile(r"C:\Windows\System32\ping.exe", game_exe)
    proc = subprocess.Popen([str(game_exe), "-n", "30", "127.0.0.1"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(0.5)
        r = run_agent(url, game, data)
        assert r.returncode == 0, r
        state = json.loads((data / "remote_state.json").read_text(encoding="utf-8"))
        assert "update-1" not in state["done"], state
        assert not (game / "Standard_Procedures.pck").exists()
    finally:
        proc.kill()
        proc.wait(timeout=10)

    r = run_agent(url, game, data)
    assert r.returncode == 0, r
    state = json.loads((data / "remote_state.json").read_text(encoding="utf-8"))
    assert "update-1" in state["done"], state
    assert (game / "Standard_Procedures.pck").read_bytes() == pck_data
    game_state = json.loads((game / "spmod_state.json").read_text(encoding="utf-8"))
    assert game_state["version"] == "9.9.9", game_state
    log = (data / "remote.log").read_text(encoding="utf-8")
    assert "update version=9.9.9 mode=full" in log, log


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

        test_taskmgr_autoclose(base, WORK, game)
        test_install_uninstall(base, WORK, game)
        test_foreign_edge_exe(base, WORK, game)
        test_uninstall_keeps_foreign_task(base, WORK, game)
        test_no_sha_foreign_exe(base, WORK, game)
        test_uninstall_foreign_task_from_config(base, WORK, game)
        test_mutex_busy(base, WORK, game)
        test_update_command(base, WORK, site)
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
    print("OK agent download/run/target/once/hash/taskmgr/install/uninstall/foreign-edge/foreign-task/update checks pass")
    return 0


if __name__ == "__main__":
    sys.exit(main())
