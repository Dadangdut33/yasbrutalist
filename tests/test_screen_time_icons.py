import base64
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "shell" / "BrutShell" / "scripts" / "screen_time_icons.ps1"


@unittest.skipUnless(os.name == "nt", "Uses Windows executable icons")
class ScreenTimeIconTests(unittest.TestCase):
    def test_icon_order_and_missing_app(self):
        with tempfile.TemporaryDirectory() as td:
            app = Path(td) / "テスト app.exe"
            shutil.copyfile(Path(os.environ["SystemRoot"]) / "System32" / "notepad.exe", app)
            paths = [str(app.with_name("missing.exe")), str(app), str(SCRIPT)]
            payload = base64.b64encode(json.dumps(paths, ensure_ascii=False).encode()).decode()
            result = subprocess.run([
                "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                "-File", str(SCRIPT), "-PathsBase64", payload,
            ], capture_output=True, timeout=15, check=True)
            missing, icon, non_executable = json.loads(result.stdout)["icons"]
            self.assertEqual((missing, non_executable), ("", ""))
            self.assertTrue(icon.startswith("data:image/png;base64,iVBOR"))
