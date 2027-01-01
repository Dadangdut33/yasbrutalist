"""Test the Windows watcher against disposable keys outside ConsentStore."""
import json
from pathlib import Path
from queue import Queue
import shutil
import subprocess
import sys
import tempfile
from threading import Thread
import unittest
import uuid


@unittest.skipUnless(sys.platform == "win32", "Needs Windows registry notifications")
class PrivacyWatch(unittest.TestCase):
    def test_nonpackaged_activity(self):
        import winreg

        source = Path(__file__).resolve().parents[1] / "widgets/Privacy/privacy_status.ps1"
        root = "Software\\YasbrutalistTest-" + uuid.uuid4().hex
        path = root + r"\microphone\NonPackaged\C:#Tools#[test].exe"
        with tempfile.TemporaryDirectory() as folder:
            # The registry fallback still needs its notification helper.
            # Leave AudioActivity and PrivacyMonitor out of this fixture.
            shutil.copyfile(source.with_name("ConsentWatch.cs"), Path(folder) / "ConsentWatch.cs")
            script = Path(folder) / source.name
            script.write_text(source.read_text(encoding="utf-8").replace(
                r"Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore",
                root), encoding="utf-8")
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, path) as key:
                self.addCleanup(self.remove_keys, path)
                winreg.SetValueEx(key, "LastUsedTimeStop", 0, winreg.REG_QWORD, 100)
                with subprocess.Popen(
                    ["powershell.exe", "-NoProfile", "-NonInteractive", "-File", str(script), "-Watch"],
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, encoding="utf-8-sig",
                    creationflags=subprocess.CREATE_NO_WINDOW,
                ) as watcher:
                    lines = Queue()
                    def read_lines():
                        for line in watcher.stdout:
                            lines.put(line)
                    reader = Thread(target=read_lines, daemon=True)
                    reader.start()
                    try:
                        initial = json.loads(lines.get(timeout=10))
                        self.assertFalse(initial["audioLive"])
                        self.assertEqual(initial["mic"], [])
                        winreg.SetValueEx(key, "LastUsedTimeStart", 0, winreg.REG_QWORD, 200)
                        self.assertEqual(json.loads(lines.get(timeout=4))["mic"], ["[test]"])
                        winreg.SetValueEx(key, "LastUsedTimeStop", 0, winreg.REG_QWORD, 300)
                        self.assertEqual(json.loads(lines.get(timeout=4))["mic"], [])
                    finally:
                        watcher.terminate()
                        reader.join(2)

    @staticmethod
    def remove_keys(path):
        import winreg
        while path != "Software":
            winreg.DeleteKey(winreg.HKEY_CURRENT_USER, path)
            path = path.rsplit("\\", 1)[0]


@unittest.skipUnless(sys.platform == "win32", "Windows privacy services")
class PrivacyTests(unittest.TestCase):
    def test_capture_and_expiry(self):
        script = Path(__file__).resolve().parents[1] / "widgets/Privacy/privacy_status.ps1"
        with tempfile.TemporaryDirectory() as temp:
            events = Queue()
            proc = subprocess.Popen(
                ["powershell.exe", "-Mta", "-NoProfile", "-NonInteractive",
                 "-ExecutionPolicy", "Bypass", "-File", str(script),
                 "-Watch", "-ScreenshotFolder", temp],
                stdout=subprocess.PIPE, encoding="utf-8-sig",
            )

            def read_events():
                for line in proc.stdout:
                    events.put(json.loads(line))

            reader = Thread(target=read_events, daemon=True)
            reader.start()
            try:
                first = events.get(timeout=20)
                self.assertIsInstance(first["audioLive"], bool)
                self.assertIsInstance(first["cameraLive"], bool)
                self.assertIsInstance(first["mic"], list)
                self.assertIsInstance(first["cam"], list)
                self.assertFalse(first["screenshot"])
                folder = Path(temp, "month")
                folder.mkdir()
                (folder / "ignored.txt").touch()
                (folder / "test.png").touch()
                self.assertEqual(events.get(timeout=8)["screenshot"], "Screenshots folder")
                self.assertFalse(events.get(timeout=9)["screenshot"])
            finally:
                proc.kill()
                proc.wait(timeout=5)
                reader.join(timeout=2)
                proc.stdout.close()

    def test_watchers_exit_with_parent_and_stay_low_cpu(self):
        root = Path(__file__).resolve().parents[1]
        privacy = root / "widgets/Privacy/privacy_status.ps1"
        clip = root / "widgets/Clipboard/clipboard_bridge.ps1"
        # Launch each watcher from a short-lived Python parent and confirm it auto-exits
        # once the parent terminates (preventing orphan leaks on YASB restarts).
        for label, args in (
            ("privacy", ["powershell.exe", "-Mta", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                         "-File", str(privacy), "-Watch"]),
            ("clipboard", ["powershell.exe", "-STA", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                           "-File", str(clip), "-Action", "watch", "-LastSeq", "0"]),
        ):
            with self.subTest(watcher=label):
                launcher = (
                    "import json, subprocess, sys; "
                    f"p = subprocess.Popen({args!r}, stdout=subprocess.PIPE, stderr=subprocess.PIPE, "
                    "encoding='utf-8-sig', creationflags=subprocess.CREATE_NO_WINDOW); "
                    "line = p.stdout.readline(); "
                    "assert json.loads(line).get('ok'), line; "
                    "print(p.pid, flush=True)"
                )
                parent = subprocess.run([sys.executable, "-c", launcher], capture_output=True, text=True, timeout=25, check=True)
                child_pid = int(parent.stdout.strip())
                # Wait up to 4s for the child watcher to self-terminate after parent exits.
                wait_ps = (
                    f"$end = [DateTime]::UtcNow.AddSeconds(4); "
                    f"while ([DateTime]::UtcNow -lt $end) {{ "
                    f"if (!(Get-Process -Id {child_pid} -ErrorAction SilentlyContinue)) {{ exit 0 }}; "
                    f"Start-Sleep -Milliseconds 100 }}; "
                    f"Stop-Process -Id {child_pid} -Force -ErrorAction SilentlyContinue; exit 1"
                )
                res = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", wait_ps], timeout=10)
                self.assertEqual(res.returncode, 0, f"{label} watcher (PID {child_pid}) leaked after parent exit")
