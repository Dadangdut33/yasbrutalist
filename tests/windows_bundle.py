"""Exercise the exact release ZIP and optionally the per-user installer on a clean Windows runner."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import zipfile


ROOT = Path(__file__).resolve().parents[1]
VERSION = json.loads((ROOT / "manifest.json").read_text(encoding="utf8"))["shellVersion"]


def exercise(folder, temp):
    program = folder / "yasbrutalist.exe"
    app = folder / "Yasbrutalist Manager.exe"
    paths = ["--target", str(temp / "test config"), "--backup-dir", str(temp / "backups")]
    env = dict(os.environ, LOCALAPPDATA=str(temp / "profile"), QT_QPA_PLATFORM="offscreen")

    def run(*args):
        return subprocess.check_output([program, *args, *paths], timeout=45, env=env)

    run("apply")
    assert (temp / "test config/shell/BrutShell/Shell.qml").is_file(), "Frozen bundle is missing shell/"
    run("backup")
    report = json.loads(run("diagnose", "--json"))
    assert report["installedVersion"] == VERSION and not report["changes"], report
    assert "error" not in report["yasb"], report
    assert report["config"].startswith("Valid YAML"), report
    lock = temp / "profile/Yasbrutalist/window.lock"
    first = subprocess.Popen([app, *paths], env=env)
    try:
        for _ in range(120):
            if lock.exists() or first.poll() is not None:
                break
            time.sleep(.1)
        assert first.poll() is None and lock.is_file(), "Manager startup failed"
        time.sleep(2)
        subprocess.run([program, "gui", *paths], timeout=10, env=env, check=True)
        assert first.poll() is None, "Second launch closed the first instance"
    finally:
        if first.poll() is None:
            first.terminate()
        first.wait(10)
        lock.unlink(missing_ok=True)
    print("Verified frozen CLI, bundle, diagnostics, GUI and single-instance launch:", folder)


def test_setup(root):
    import winreg

    key = r"Software\Microsoft\Windows\CurrentVersion\Uninstall\{92BF9568-A32A-4577-8AAB-00C9287C5AF6}_is1"
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key):
            raise RuntimeError("Installer test requires a clean runner without a previous installation.")
    except FileNotFoundError:
        pass
    directory = root / "test install"
    switches = ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"]
    setup = ROOT / f"dist/yasbrutalist-v{VERSION}-setup.exe"
    subprocess.run([setup, *switches, "/NOICONS", "/TASKS=", f"/DIR={directory}"], check=True, timeout=150)
    try:
        assert (directory / "installed.flag").exists()
        exercise(directory, root)
    finally:
        subprocess.run([directory / "unins000.exe", *switches], check=True, timeout=100)
    assert not (directory / "Yasbrutalist Manager.exe").exists()
    assert (root / "test config/config.yaml").exists(), "Uninstall touched the YASB config"


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--setup", action="store_true", help="Also install and uninstall on a clean Windows runner")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as name:
        temp = Path(name)
        with zipfile.ZipFile(ROOT / f"dist/yasbrutalist-v{VERSION}-portable.zip") as archive:
            archive.extractall(temp / "portable")
        exercise(temp / "portable", temp)
        if args.setup:
            test_setup(temp)
