"""Check the log-based screen reload recovery policy."""
import os
import subprocess
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1] / "shell" / "BrutShell" / "scripts"
PS = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass"]


@unittest.skipUnless(os.name == "nt", "Windows PowerShell")
class ScreenRecoveryTests(unittest.TestCase):
    def test_screen_reload_timeout(self):
        code = r"""
        . ./reload_guard.ps1
        $lines = @(
            '2027-01-01 16:52:01,069 [INFO] [MainThread] [root/controller.py:20]: Reloading Application because of screen update.',
            '2027-01-01 16:52:01,874 [INFO] [MainThread] [root/log.py:110]: YASB v3.0.0',
            '2027-01-01 16:52:01,880 [INFO] [MainThread] [root/single_instance.py:36]: Waiting for previous YASB instance to exit...',
            '2027-01-01 16:52:11,897 [ERROR] [MainThread] [root/single_instance.py:29]: Timeout waiting for previous instance. Aborting start.'
        )
        $now = [datetime]'2027-01-01 16:52:13'
        $start = $now.AddHours(-1)
        if ((Get-ReloadState $lines $start $now) -ne 'retry') { throw 'No retry' }
        if ((Get-ReloadState $lines[1..3] $start $now) -eq 'retry') { throw 'Manual reload' }
        if ((Get-ReloadState $lines $now.AddSeconds(-1) $now) -eq 'retry') { throw 'Retry loop' }
        if ((Get-ReloadState $lines $start $now.AddMinutes(1)) -eq 'retry') { throw 'Stale' }
        if ((Get-ReloadState ($lines + $lines[1]) $start $now) -eq 'retry') { throw 'Already restarted' }
        $lines[3] = $lines[3].Replace('Timeout waiting for previous instance. Aborting start.', 'Previous instance exited, continuing startup.')
        if ((Get-ReloadState $lines $start $now) -eq 'retry') { throw 'Normal reload' }
        """
        subprocess.run(PS + ["-Command", code], cwd=SHELL, check=True, timeout=10)
