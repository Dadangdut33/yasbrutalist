"""Test the Windows watcher against disposable keys outside ConsentStore."""
import json
from pathlib import Path
from queue import Queue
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
            script = Path(folder) / source.name
            script.write_text(source.read_text(encoding="utf-8").replace(
                r"Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore",
                root), encoding="utf-8")
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, path) as key:
                self.addCleanup(self.remove_keys, path)
                winreg.SetValueEx(key, "LastUsedTimeStop", 0, winreg.REG_QWORD, 100)
                with subprocess.Popen(
                    ["powershell.exe", "-NoProfile", "-NonInteractive", "-File", str(script), "-Watch"],
                    stdout=subprocess.PIPE, encoding="utf-8-sig", creationflags=subprocess.CREATE_NO_WINDOW,
                ) as watcher:
                    lines = Queue()
                    def read_lines():
                        for line in watcher.stdout:
                            lines.put(line)
                    reader = Thread(target=read_lines, daemon=True)
                    reader.start()
                    try:
                        self.assertEqual(json.loads(lines.get(timeout=10))["mic"], [])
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
