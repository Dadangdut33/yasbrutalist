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

    def test_zip_updates_without_expand_archive(self):
        # A PowerShell 7 module on the Windows PowerShell path can fail even for
        # a valid ZIP. Stub the download only and exercise both real ZIP layouts.
        code = r"""
        function Expand-Archive { throw 'Incompatible archive module' }
        function Invoke-WebRequest($Uri,$Headers,$OutFile,$TimeoutSec,[switch]$UseBasicParsing) {
            [IO.File]::Copy($env:ARCHIVE,$OutFile)
        }
        function Invoke-RestMethod {
            @{tag_name='v1.2.3';assets=@(@{name='yasbrutalist.zip';browser_download_url='fixture'})}
        }
        & ./updater.ps1 -TargetDir $env:DEST -Action update -Channel $env:CHANNEL -Revision $env:REVISION
        """
        def run(channel, revision):
            result = subprocess.run(PS + ["-Command", code], cwd=SHELL, capture_output=True,
                                    check=True, timeout=30, env={**os.environ, "DEST": str(self.target),
                                    "CHANNEL": channel, "REVISION": revision, "ARCHIVE": str(archive)})
            return json.loads(result.stdout.decode("utf-8-sig"))

        archive = self.root / "build.zip"
        for channel, prefix, revision in (("nightly", "repo-commit/", "a"*40), ("release", "", "v1.2.3")):
            old = self.widget.read_bytes()
            moved = "shell/BrutKit/Raised.qml"
            renamed = "shell/BrutShell/scripts/backdrop_daemon.ps1"
            stale_dir_file = "shell/BrutShell/legacy/Obsolete.cs"
            custom_user = "widgets/UserCustom/UserCustom.qml"
            for rel in (moved, renamed, stale_dir_file, custom_user):
                (self.target / rel).parent.mkdir(parents=True, exist_ok=True)
                (self.target / rel).write_text("previous")
            with zipfile.ZipFile(archive, "w") as bundle:
                bundle.writestr(prefix + "manifest.json", json.dumps(
                    {"id": "dadangdut33.yasbrutalist", "shellVersion": "1.3.0" if channel == "nightly" else "1.2.3"}))
                for file in ("config.yaml", "shell/BrutShell/Shell.qml", "layouts/neobrutal.qml",
                             "themes/neobrutal.qml", "widgets/one.qml"):
                    bundle.writestr(prefix + file, channel)
                bundle.write(SHELL / "qml_moves.json", prefix + "shell/BrutShell/scripts/qml_moves.json")
                bundle.writestr(prefix + "shell/BrutKit/components/Raised.qml", channel)
                bundle.writestr(prefix + "shell/BrutShell/scripts/shell_daemon.ps1", channel)
            result = run(channel, revision)
            self.assertTrue(result["ok"], result)
            self.assertEqual((Path(result["backupDir"]) / "widgets/one.qml").read_bytes(), old)
            self.assertEqual(self.widget.read_text(), channel)
            for rel in (moved, renamed, stale_dir_file):
                self.assertFalse((self.target / rel).exists())
                self.assertEqual((Path(result["backupDir"]) / rel).read_text(), "previous")
            self.assertFalse((self.target / "shell/BrutShell/legacy").exists())
            self.assertEqual((self.target / custom_user).read_text(), "previous")
            self.assertEqual(self.config.read_bytes(), CONFIG.encode())
            meta = json.loads((self.target / ".yasbrutalist-install.json").read_text(encoding="utf-8-sig"))
            self.assertEqual(meta["channel"], channel)
            self.assertEqual(meta["commit"], revision if channel == "nightly" else "")
        installed = self.call("inspect", "-SkipInventory")
        self.assertEqual((installed["channel"], installed["shellVersion"], installed["commit"]), ("release", "1.2.3", ""))
        self.assertFalse(run("nightly", "b"*40)["updatedFiles"])
        self.assertFalse(run("release", "v1.2.3")["updatedFiles"])
        self.assertEqual(self.call("inspect", "-SkipInventory")["channel"], "release")
        self.assertEqual(self.config.read_bytes(), CONFIG.encode())
        with zipfile.ZipFile(archive, "w") as bundle:
            bundle.writestr("../outside", "escape")
        self.assertFalse(run("nightly", "b"*40)["ok"])
        self.assertEqual(self.widget.read_text(), "release")
        self.assertEqual(self.config.read_bytes(), CONFIG.encode())

    def test_zip_worker_stops_before_copy_and_rolls_back(self):
        # Only the isolated snapshot is used. A live YASB must never be stopped here.
        code = r"""
        . ./backup_store.ps1
        . ./addon_transfer.ps1
        . ./payload_io.ps1
        function Get-BackupRoot { return $env:TEST_BACKUPS }
        function yasbc { if ($args[0] -eq '-c') { return $env:TEST_DEST }; throw 'Unexpected command' }
        function Invoke-ConfirmedAddon { throw 'Unexpected native install' }
        $old = Join-Path $env:TEST_DEST 'widgets\one.qml'
        $script:stopped = $false
        function Stop-RunningBar {
            if (!$script:stopped -and [IO.File]::ReadAllText($old) -ne 'new version') { throw 'Premature write' }
            $script:stopped = $true
        }
        $snapshot = New-FullBackup $env:TEST_DEST 'pre-zip'
        Copy-Item ./payload_io.ps1 $snapshot.path
        $stage = Join-Path $snapshot.path 'payload'
        $null = Copy-ShellPayload $env:TEST_SOURCE $stage 'stage' -FullBackup
        if (Test-Path (Join-Path $stage 'config.yaml')) { throw 'Staged user settings' }
        $request = Join-Path $snapshot.path 'update-request.json'
        [IO.File]::WriteAllText($request,'{"channel":"nightly","version":"1.2.3","commit":"abc123"}')
        # Fail the metadata write after the live files were copied.
        $metadata = Join-Path $env:TEST_DEST '.yasbrutalist-install.json'
        [void][IO.Directory]::CreateDirectory($metadata)
        try { Invoke-AddonTransfer $snapshot.path zip; throw 'No rollback' }
        catch { if ($_.Exception.Message -notmatch 'WriteAllText') { throw } }
        if ([IO.File]::ReadAllText($old) -ne 'new version') { throw 'Rollback failed' }
        [IO.Directory]::Delete($metadata)
        $script:stopped = $false
        Invoke-AddonTransfer $snapshot.path zip
        if (!$script:stopped) { throw 'YASB was still active' }
        exit 0
        """
        source = self.root / "package"
        (source / "widgets").mkdir(parents=True)
        (source / "widgets/one.qml").write_text("updated")
        (source / "config.yaml").write_text("starter")
        (source / "manifest.json").write_text(json.dumps({"id": "dadangdut33.yasbrutalist", "shellVersion": "1.2.3"}))
        (self.target / "manifest.json").write_text("{}")
        subprocess.run(PS + ["-Command", code], cwd=SHELL, check=True, timeout=30,
                       env={**os.environ, "TEST_DEST": str(self.target), "TEST_SOURCE": str(source),
                            "TEST_BACKUPS": str(self.history)})
        self.assertEqual(self.widget.read_bytes(), b"updated")
        self.assertEqual(self.config.read_bytes(), CONFIG.encode())
        self.assertEqual((self.target / "config.yaml.bak").read_bytes(), b"previous")
        self.assertEqual(json.loads((self.target / ".yasbrutalist-install.json").read_bytes())["commit"], "abc123")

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

    def test_hidden_installer_sends_one_answer_and_times_out(self):
        stub = self.root / "prompt.ps1"
        stub.write_text("""
        [Console]::Out.Write('Do you want to install it? [y/N] ')
        if ([Console]::In.ReadLine() -ne 'y') { exit 3 }
        if ($null -ne [Console]::In.ReadLine()) { exit 4 }
        [Console]::Out.WriteLine('x' * 80000)
        [Console]::Error.WriteLine('x' * 80000)
        exit 0
        """, encoding="utf-8")
        code = r"""
        . ./addon_transfer.ps1
        # Simulate GitHub Actions / Windows UTF-8 hosts where Console.InputEncoding has a 3-byte BOM.
        [Console]::InputEncoding = [Text.Encoding]::UTF8
        $exe = (Get-Command powershell.exe).Source
        Invoke-InstallerProcess $exe ('-NoProfile -NonInteractive -File "' + $env:STUB + '"') 8000
        try { Invoke-InstallerProcess $exe '-NoProfile -Command "Start-Sleep 8"' 400; throw 'No timeout' }
        catch { if ($_.Exception.Message -notmatch 'timed out') { throw } }
        try { Invoke-InstallerProcess $exe '-NoProfile -Command "exit 1"'; throw 'No failure' }
        catch { if ($_.Exception.Message -notmatch 'yasbc returned 1') { throw } }
        exit 0
        """
        subprocess.run(PS + ["-Command", code], cwd=SHELL, stdin=subprocess.DEVNULL, check=True, timeout=20,
                       env={**os.environ, "STUB": str(stub)})

    def test_verified_update_and_no_op(self):
        code = r"""
        . ./backup_store.ps1
        . ./addon_transfer.ps1
        function Get-BackupRoot { return $env:TEST_BACKUPS }
        function Stop-RunningBar {}
        function yasbc { if ($args[0] -eq '-c') { return $env:TEST_DEST }; throw 'Unexpected call' }
        $manifest = Join-Path $env:TEST_DEST 'manifest.json'
        $layout = Join-Path $env:TEST_DEST 'config.yaml'
        $base = @{id='dadangdut33.yasbrutalist'; source='https://github.com/Dadangdut33/yasbrutalist'; version=7; shellVersion='0.5.0'}
        $base | ConvertTo-Json | Set-Content $manifest
        $external = Join-Path $env:LOCALAPPDATA 'YASB\data\dadangdut33.yasbrutalist\BrutShell\settings.yaml'
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $external))
        [IO.File]::Copy($layout, $external)
        $snap = New-FullBackup $env:TEST_DEST pre-update
        [IO.File]::WriteAllText((Join-Path $snap.path 'update-request.json'), '{"starter":"starter","revision":"v0.5.1"}')
        function Invoke-ConfirmedAddon {}
        try { Invoke-AddonTransfer $snap.path update; throw 'Accepted no-op' }
        catch { if ($_.Exception.Message -notmatch 'did not install') { throw } }
        function Invoke-ConfirmedAddon {
            $base.version = 8
            $base.shellVersion = '0.5.1'
            $base | ConvertTo-Json | Set-Content $manifest
            [IO.File]::WriteAllText($layout,'starter')
            $banner = Join-Path $env:TEST_DEST 'shell\BrutShell\overlays\Onboarding\RestoreBanner.qml'
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $banner))
            [IO.File]::WriteAllText($banner,'test')
        }
        Invoke-AddonTransfer $snap.path update
        if ((Read-NormalizedConfig $layout) -ne 'starter') { throw 'Expected countdown handoff' }
        exit 0
        """
        subprocess.run(PS + ["-Command", code], cwd=SHELL, check=True, timeout=20,
                       env={**os.environ, "TEST_DEST": str(self.target), "TEST_BACKUPS": str(self.history),
                            "LOCALAPPDATA": str(self.root / "local")})
        self.assertEqual((self.root / "local/YASB/data/dadangdut33.yasbrutalist/BrutShell/settings.yaml").read_bytes(), CONFIG.encode())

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
            throw 'Unexpected call'
        }
        function Invoke-ConfirmedAddon($action) {
            if ($action -ne 'migrate' -and $action -ne 'update') { throw 'Unexpected call' }
            [IO.Directory]::Move($env:TEST_DEST, "$env:TEST_DEST-$expected")
            [void][IO.Directory]::CreateDirectory($env:TEST_DEST)
            [IO.File]::WriteAllText("$env:TEST_DEST\config.yaml", 'starter')
            [IO.File]::WriteAllText("$env:TEST_DEST\manifest.json", '{"id":"dadangdut33.yasbrutalist","source":"https://github.com/Dadangdut33/yasbrutalist","version":7}')
            if ($expected -eq 'update') { throw 'yasbc returned 1.' }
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

    def test_stream_progress_backup_inspect_and_restore(self):
        def run_stream(*extra):
            proc = subprocess.run(
                PS + ["-File", str(SHELL / "updater.ps1"), "-StreamProgress", "-TargetDir", str(self.target), *extra],
                capture_output=True, timeout=35, check=True,
            )
            lines = [json.loads(line) for line in proc.stdout.decode("utf-8-sig").splitlines() if line.strip()]
            progress = [m for m in lines if m.get("progress") is True]
            finals = [m for m in lines if not m.get("progress")]
            self.assertGreaterEqual(len(progress), 2, lines)
            self.assertEqual(len(finals), 1, lines)
            percents = [int(m["percent"]) for m in progress]
            self.assertEqual(percents, sorted(percents), percents)
            self.assertTrue(all(0 <= p <= 100 and m.get("step") for p, m in zip(percents, progress)))
            return progress, finals[0]

        _, b_res = run_stream("-Action", "backup")
        self.assertTrue(b_res["ok"], b_res)
        _, i_res = run_stream("-Action", "inspect")
        self.assertTrue(i_res["ok"], i_res)
        self.assertGreaterEqual(i_res["backupCount"], 1)
        self.widget.write_bytes(b"changed-for-stream")
        _, r_res = run_stream("-Action", "restore", "-Revision", b_res["backupName"])
        self.assertTrue(r_res["ok"], r_res)
        self.assertEqual(self.widget.read_bytes(), b"new version")

    def test_stable_update_from_nightly_prioritizes_yasbc_migrate(self):
        # Switching from Nightly (no manifest.source) back to Stable when yasbc manages
        # the active config directory must use yasbc migrate so Backups recognizes yasbc again.
        (self.target / "manifest.json").write_text(json.dumps({
            "id": "dadangdut33.yasbrutalist", "version": 14, "shellVersion": "0.6.2"
        }), encoding="utf-8")
        (self.target / ".yasbrutalist-install.json").write_text(json.dumps({
            "channel": "nightly", "commit": "a" * 40, "version": "0.6.2"
        }), encoding="utf-8")
        fake_bin = self.root / "fakebin"
        fake_bin.mkdir()
        (fake_bin / "yasbc.exe").write_text("", encoding="utf-8")
        code = r"""
        $ErrorActionPreference = 'Stop'
        $global:capturedMode = ''
        function Start-Process {
            param($FilePath, $WindowStyle, $WorkingDirectory, $ArgumentList)
            $idx = [Array]::IndexOf($ArgumentList, '-Mode')
            if ($idx -ge 0 -and ($idx + 1) -lt $ArgumentList.Length) { $global:capturedMode = $ArgumentList[$idx + 1] }
        }
        function Get-Command {
            param($Name, $CommandType, $ErrorAction)
            if ($Name -eq 'yasbc' -or $Name -eq 'yasbc.exe') {
                return [pscustomobject]@{ Source = 'yasbc-stub' }
            }
            return Microsoft.PowerShell.Core\Get-Command @PSBoundParameters
        }
        function yasbc-stub {
            if ($args[0] -eq '-c') { return $env:TEST_DEST }
            throw "Unexpected yasbc call: $($args -join ' ')"
        }
        $raw = & ./updater.ps1 -Action update -Channel release -Revision v0.6.2
        $obj = $raw | ConvertFrom-Json
        if (!$obj.ok -or !$obj.pending) { throw "Expected pending yasbc handoff: $raw" }
        if ($global:capturedMode -ne 'migrate') { throw "Expected migrate mode, got '$($global:capturedMode)'" }
        Write-Output "MODE=$($global:capturedMode)"
        """
        proc = subprocess.run(
            PS + ["-Command", code], cwd=SHELL, capture_output=True, check=True, timeout=30,
            env={**os.environ, "TEST_DEST": str(self.target)},
        )
        self.assertIn("MODE=migrate", proc.stdout.decode("utf-8-sig"))

    def test_stop_install_helpers_clears_folder_locks_only_inside_target(self):
        # Stop-InstallHelpers must terminate detached scripts running from inside target
        # (like reload_guard.ps1) while leaving sibling backup-dir processes untouched.
        target_script = self.target / "shell" / "hold.ps1"
        target_script.parent.mkdir(parents=True, exist_ok=True)
        target_script.write_text("Start-Sleep -Seconds 30\n", encoding="utf-8")
        backup_script = self.history / "keep.ps1"
        backup_script.write_text("Start-Sleep -Seconds 30\n", encoding="utf-8")
        holder = subprocess.Popen(PS + ["-File", str(target_script)])
        keeper = subprocess.Popen(PS + ["-File", str(backup_script)])
        try:
            code = r"""
            . ./addon_transfer.ps1
            Stop-InstallHelpers $env:TEST_DEST
            """
            subprocess.run(PS + ["-Command", code], cwd=SHELL, check=True, timeout=20,
                           env={**os.environ, "TEST_DEST": str(self.target)})
            self.assertIsNotNone(holder.wait(timeout=5))
            self.assertIsNone(keeper.poll(), "Sibling yasb-backups process must not be stopped")
        finally:
            for p in (holder, keeper):
                if p.poll() is None:
                    p.terminate()
                    try:
                        p.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        p.kill()
