import json
import subprocess
import sys
import unittest
from pathlib import Path


def run(*args):
    script = Path(__file__).resolve().parents[1] / "widgets/Performance/processes.ps1"
    return json.loads(subprocess.check_output([
        "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", str(script), *args
    ], timeout=20))


class ProcessTests(unittest.TestCase):
    def test_live_sample_and_pid_reuse_guard(self):
        # Exercise End task only on a private, disposable child.
        with subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"]) as child:
            try:
                result = run()
                self.assertGreater(result["cores"], 0)
                sample = next(row for row in result["items"] if row["pid"] == child.pid)
                self.assertGreater(sample["ram"], 0)
                self.assertGreater(sample["threads"], 0)
                args = ["-EndId", str(child.pid), "-StartedTicks"]
                self.assertFalse(run(*args, "1")["ok"])
                self.assertIsNone(child.poll())
                self.assertTrue(run(*args, sample["ticks"])["ok"])
                child.wait(timeout=5)
            finally:
                if child.poll() is None:
                    child.terminate()
