"""Exercise the same Windows PowerShell entry point as the Settings window."""
import ctypes
import json
import os
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1] / "shell" / "BrutShell" / "scripts"
PS = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass"]
CONFIG = '# Yasbrutalist v1 {"label":"東京"}\r\nbars: {}\r\n'


@unittest.skipUnless(os.name == "nt", "Windows PowerShell")
class BackupTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name) / "test 東京"
        self.target = self.root / "yasb"
        self.history = self.root / "yasb-backups"
        self.history.mkdir(parents=True)
        self.config = self.target / "config.yaml"
        self.widget = self.target / "widgets" / "one.qml"
        self.widget.parent.mkdir(parents=True)
        self.widget.write_bytes(b"new version")
        self.config.write_bytes(CONFIG.encode())
        (self.target / ".env").write_bytes(b"private")
        (self.target / "config.yaml.bak").write_bytes(b"previous")
        (self.target / "empty.txt").touch()

    def call(self, action, *flags, ok=True):
        proc = subprocess.run(PS + ["-File", str(SHELL / "updater.ps1"), "-TargetDir",
                                    str(self.target), "-Action", action, *flags],
                              capture_output=True, timeout=35, check=True)
        result = json.loads(proc.stdout.decode("utf-8-sig"))
        self.assertEqual(result["ok"], ok, result)
        return result

    def test_history_zip_restore_and_undo(self):
        name = "backup_dadangdut33.yasbrutalist_2026-12-30_110858.zip"
        for day in range(1, 28):
            folder = self.history / f"202612{day:02d}-115930-040-update" / "widgets"
            folder.mkdir(parents=True)
            (folder / "a.qml").touch()
        with zipfile.ZipFile(self.history / name, "w") as archive:
            archive.writestr("config.yaml", CONFIG.replace("東京", "京都"))
            archive.writestr("widgets/one.qml", "old version")
            archive.writestr(".env", "do not overwrite")
        folder = self.history / "backup_example_2026-12-02_220000"
        folder.mkdir()
        (folder / "config.yaml").write_bytes(CONFIG.encode())
        result = self.call("inspect")
        self.assertEqual(result["backupCount"], 29)
        self.assertEqual(result["latestBackup"], name)
        self.assertEqual(result["backups"][-3]["name"], folder.name)
        self.assertEqual(self.call("readSettings", "-Revision", name)["configText"], CONFIG.replace("東京", "京都"))
        restored = self.call("restore", "-Revision", name)
        self.assertEqual(restored["restoredFiles"], 1)
        self.assertEqual(self.config.read_bytes(), CONFIG.encode())
        self.assertEqual(self.widget.read_bytes(), b"old version")
        self.call("restore", "-Revision", name, "-IncludeConfig")
        self.assertIn("京都".encode(), self.config.read_bytes())
        self.assertEqual((self.target / ".env").read_bytes(), b"private")
        self.call("restore", "-Revision", restored["safetyBackup"], "-IncludeConfig")
        self.assertEqual(self.config.read_bytes(), CONFIG.encode())
        self.assertEqual(self.widget.read_bytes(), b"new version")

    def test_reject_corrupt_or_missing(self):
        with zipfile.ZipFile(self.history / "broken.zip", "w") as archive:
            archive.writestr("widgets/one.qml", "bad")
            archive.writestr("../escaped", "bad")
        self.call("restore", "-Revision", "broken.zip", ok=False)
        self.call("restore", "-Revision", "does-not-exist", ok=False)
        self.assertEqual(self.widget.read_bytes(), b"new version")
        backup = self.call("backup")
        files = Path(backup["backupDir"]) / "files"
        self.assertFalse((files / ".env").exists())
        (files / "widgets/one.qml").write_bytes(b"corrupt")
        self.call("restore", "-Revision", backup["backupName"], ok=False)
        self.assertEqual(self.widget.read_bytes(), b"new version")

    def test_migration_and_failed_update_preserve_settings(self):
        # Stub all process control and native commands. The simulated addon replaces
        # the entire temporary install, including the running updater's scripts.
        code = r"""
        $ErrorActionPreference = 'Stop'
        . ./backup_store.ps1
        . ./addon_transfer.ps1
        function Get-BackupRoot { return $env:TEST_BACKUPS }
        function Stop-RunningBar {}
        function yasbc {
            if ($args[0] -eq '-c') { return $env:TEST_DEST }
            if ($args[0] -ne 'addons' -or $args[1] -ne $expected) { throw 'Unexpected call' }
            $global:LASTEXITCODE = 0
            [IO.Directory]::Move($env:TEST_DEST, "$env:TEST_DEST-$expected")
            [void][IO.Directory]::CreateDirectory($env:TEST_DEST)
            [IO.File]::WriteAllText("$env:TEST_DEST\config.yaml", 'starter')
            [IO.File]::WriteAllText("$env:TEST_DEST\manifest.json", '{"id":"dadangdut33.yasbrutalist","source":"test"}')
            if ($expected -eq 'update') { $global:LASTEXITCODE = 1 }
        }
        $expected = 'install'
        $snap = New-FullBackup $env:TEST_DEST pre-migrate
        Invoke-AddonTransfer $snap.path migrate
        [IO.File]::WriteAllText("$env:TEST_DEST/recover.txt", "original")
        $expected = 'update'
        $snap = New-FullBackup $env:TEST_DEST pre-update
        try { Invoke-AddonTransfer $snap.path update; throw 'Expected update failure' }
        catch { if ($_.Exception.Message -ne 'yasbc returned 1.') { throw } }
        exit 0
        """
        subprocess.run(PS + ["-Command", code], cwd=SHELL, check=True, timeout=25,
                       env={**os.environ, "TEST_DEST": str(self.target), "TEST_BACKUPS": str(self.history)})
        self.assertEqual(self.config.read_bytes(), CONFIG.encode())
        self.assertEqual((self.target / "config.yaml.bak").read_bytes(), b"previous")
        self.assertTrue((self.root / "yasb-update").is_dir())
        self.assertEqual((self.target / "recover.txt").read_text(), "original")

    def test_short_83_path_backup_and_restore(self):
        # GitHub Actions Windows runners expose %TEMP% via 8.3 short paths (e.g. RUNNER~1)
        # while Get-ChildItem returns expanded long paths. Ensure relative slicing stays exact.
        buf = ctypes.create_unicode_buffer(4096)
        n = ctypes.windll.kernel32.GetShortPathNameW(str(self.target), buf, len(buf))
        short_target = buf.value if n else str(self.target)
        proc = subprocess.run(
            PS + ["-File", str(SHELL / "updater.ps1"), "-TargetDir", short_target, "-Action", "backup"],
            capture_output=True, timeout=35, check=True,
        )
        backup = json.loads(proc.stdout.decode("utf-8-sig"))
        self.assertTrue(backup["ok"], backup)
        files = Path(backup["backupDir"]) / "files"
        self.assertTrue((files / "config.yaml").is_file())
        self.assertTrue((files / "widgets" / "one.qml").is_file())
        self.widget.write_bytes(b"modified")
        proc2 = subprocess.run(
            PS + ["-File", str(SHELL / "updater.ps1"), "-TargetDir", short_target, "-Action", "restore",
                  "-Revision", backup["backupName"], "-IncludeConfig"],
            capture_output=True, timeout=35, check=True,
        )
        restored = json.loads(proc2.stdout.decode("utf-8-sig"))
        self.assertTrue(restored["ok"], restored)
        self.assertEqual(self.widget.read_bytes(), b"new version")
