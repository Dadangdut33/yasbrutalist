"""Offline Windows Manager tests. Never control a live YASB instance."""
import hashlib
import io
import json
import os
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest import mock

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PyQt6.QtTest import QTest

from yasbrutalist import addons, cli, gui, manager, updates, SHELL_ID


def archive(**entries):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as release:
        for name, value in entries.items():
            release.writestr(name, value)
    return buf.getvalue()


class ManagerTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.target = self.root / "config"
        self.backups = self.root / "backups"
        self.paths = ["--target", str(self.target), "--backup-dir", str(self.backups)]
        env = mock.patch.dict(os.environ, LOCALAPPDATA=str(self.root / "profile"))
        env.start()
        self.addCleanup(env.stop)

    def command(self, *args):
        return gui.invoke([*args, *self.paths])

    def test_diagnostics(self):
        self.target.mkdir()
        (self.target / "config.yaml").write_text("bars: [\n")
        with mock.patch.object(manager, "control", return_value='[{"pid":1,"total":2,"visible":2,"responding":false}]'):
            report = json.loads(self.command("doctor", "--json"))
        self.assertEqual(report["yasb"]["state"], "Unresponsive")
        self.assertIn("Invalid YAML", report["config"])
        tool_ids = {t["id"] for t in report.get("tools", [])}
        self.assertTrue({"yasb", "managerGui", "yasbrutalistCli", "dwm", "fonts", "powershell"}.issubset(tool_ids))

    def test_process_dispatch(self):
        with mock.patch.object(manager, "control", return_value="OK") as control:
            for op in ("start", "stop", "reload", "restart"):
                self.assertEqual(gui.invoke([op]), "OK")
                control.assert_called_with(op)
            control.reset_mock()
            with mock.patch.object(cli, "confirm_prompt", return_value=False):
                self.assertRaisesRegex(RuntimeError, "Cancelled", gui.invoke, ["kill"])
            control.assert_not_called()
            self.assertEqual(gui.invoke(["kill", "--yes"]), "OK")
            control.assert_called_once_with("kill")

    def test_verify_before_restore(self):
        self.command("apply")
        self.command("backup")
        folder = cli.list_backups(self.backups)[0]["filesRoot"]
        (folder / "config.yaml").write_text("damaged")
        original = (self.target / "config.yaml").read_bytes()
        with self.assertRaisesRegex(RuntimeError, "checksum"):
            self.command("restore", "--latest", "--yes")
        self.assertEqual((self.target / "config.yaml").read_bytes(), original)
        (folder / "config.yaml").unlink()
        with self.assertRaisesRegex(RuntimeError, "incomplete"):
            self.command("restore", "--latest", "--yes")
        with self.assertRaisesRegex(RuntimeError, "separate"):
            gui.invoke(["backup", "--target", str(self.target), "--backup-dir", str(self.target / "backups")])

    def test_download_and_verify(self):
        content = b"portable manager"
        name = "yasbrutalist-v1.0.0-portable.zip"
        for good in (False, True):
            checksum = hashlib.sha256(content if good else b"other").hexdigest()
            sums = f"\ufeff{checksum}  {name}\r\n".encode()
            with mock.patch("urllib.request.urlopen", side_effect=[io.BytesIO(sums), io.BytesIO(content)]):
                if good:
                    path = updates.download("v1.0.0", name, self.root)
                    self.assertEqual(path.read_bytes(), content)
                else:
                    with self.assertRaisesRegex(ValueError, "Checksum"):
                        updates.download("v1.0.0", name, self.root)
                    (self.root / name).unlink(missing_ok=True)
        malicious = self.root / "bad.zip"
        malicious.write_bytes(archive(**{"../outside": "bad"}))
        self.assertRaises(ValueError, updates.unpack, malicious, self.root / "stage")
        self.assertFalse((self.root / "outside").exists())

    def test_downloaded_shell_update(self):
        self.command("apply")
        custom = self.target / "config.yaml"
        custom.write_text("my layout")
        package = self.root / "shell.zip"
        tag = "v999.0.1"
        package.write_bytes(archive(**{
            "manifest.json": json.dumps({"id": SHELL_ID, "shellVersion": tag[1:]}),
            "config.yaml": "starter",
            "shell/BrutShell/Shell.qml": "new",
            "layouts/neobrutal.qml": "new",
            "themes/neobrutal.qml": "new",
        }))
        with mock.patch.object(updates, "stable", return_value=tag), mock.patch.object(
                updates, "download", return_value=package) as fetch:
            self.command("update", "--latest", "--dry-run")
            self.assertFalse(self.backups.exists())
            self.assertRaisesRegex(RuntimeError, "changed", self.command, "update", "--latest", "--expected-tag", "v1.0.0")
            self.command("update", "--latest")
            self.assertEqual(custom.read_text(), "my layout")
            self.assertEqual(cli.inspect_target(self.target)["version"], tag[1:])
            self.assertEqual(len(cli.list_backups(self.backups)), 1)
            fetch.reset_mock()
            self.command("update", "--latest")
            fetch.assert_not_called()

    def test_native_update_confirmation_and_recovery(self):
        self.target = self.root / "夜間 config"
        self.paths[1] = str(self.target)
        layout = self.target / "config.yaml"
        previous = self.target / "config.yaml.bak"
        manifest = self.target / "manifest.json"
        shell = self.target / "shell/BrutShell/Shell.qml"
        shell.parent.mkdir(parents=True)
        old = dict(id=SHELL_ID, source=addons.SOURCE, version=7, shellVersion="0.5.0")
        new = dict(old, version=8, shellVersion="0.5.1")
        manifest.write_text(json.dumps(old))
        layout.write_bytes("custom 東京\r\n".encode())
        previous.write_bytes(b"previous")
        shell.write_bytes(b"old shell")

        def run(cmd, **options):
            if cmd[1:] == ["-c"]:
                return subprocess.CompletedProcess(cmd, 0, str(self.target), "")
            self.assertEqual(cmd[1:], ["addons", "update", SHELL_ID])
            self.assertEqual(options["input"], "y\n")
            self.assertLessEqual(options["timeout"], 120)
            layout.write_bytes(b"starter")
            previous.unlink()
            shell.write_bytes(b"new shell")
            if case == "timeout":
                raise subprocess.TimeoutExpired(cmd, 120)
            if case == "failure":
                manifest.unlink()
                return subprocess.CompletedProcess(cmd, 1, "", "failed")
            data = {"noop": old, "wrong": dict(new, shellVersion="0.6.0"),
                    "counter": dict(new, version=7)}.get(case, new)
            manifest.write_text(json.dumps(data))
            return subprocess.CompletedProcess(cmd, 0, "done", "")

        with mock.patch.object(cli, "yasbc_path", return_value="fake.exe"), \
                mock.patch.object(updates, "stable", return_value="v0.5.1"), \
                mock.patch.object(updates, "download") as fallback, \
                mock.patch.object(subprocess, "run", side_effect=run) as process:
            for case in ("noop", "wrong", "counter", "timeout", "failure", "success"):
                with self.subTest(case=case):
                    process.reset_mock()
                    if case == "success":
                        self.assertIn("v0.5.1", self.command("update", "--latest"))
                        self.assertEqual(cli.read_manifest(self.target), new)
                    else:
                        with self.assertRaisesRegex(RuntimeError, "Addon installation failed"):
                            self.command("update", "--latest")
                        self.assertEqual(cli.read_manifest(self.target), old)
                        self.assertEqual(shell.read_bytes(), b"old shell")
                    self.assertEqual(process.call_count, 2)
                    fallback.assert_not_called()
                    self.assertEqual(layout.read_bytes(), "custom 東京\r\n".encode())
                    self.assertEqual(previous.read_bytes(), b"previous")
            manifest.write_text(json.dumps(dict(old, source="https://example.com/another")))
            process.reset_mock()
            with self.assertRaisesRegex(RuntimeError, "official repository"):
                self.command("update", "--latest")
            process.assert_not_called()

        # Plain `update` (without --latest) accepts an already up-to-date addon without failing.
        manifest.write_text(json.dumps(new))
        def run_current(cmd, **options):
            if cmd[1:] == ["-c"]:
                return subprocess.CompletedProcess(cmd, 0, str(self.target), "")
            return subprocess.CompletedProcess(cmd, 0, "Already up to date", "")
        with mock.patch.object(cli, "yasbc_path", return_value="fake.exe"), \
                mock.patch.object(subprocess, "run", side_effect=run_current):
            self.assertIn("Already up to date", self.command("update"))
            self.assertEqual(layout.read_bytes(), "custom 東京\r\n".encode())

    def test_manager_spec_bundles_shell_directory(self):
        spec = (Path(__file__).resolve().parents[1] / "installer" / "manager.spec").read_text(encoding="utf-8")
        self.assertIn('("shell", "layouts", "themes", "widgets")', spec)

    def test_manager_updates(self):
        tag = "v999.0.0"
        def download(version, name, folder):
            path = folder / name
            path.write_bytes(archive(**{"Yasbrutalist Manager.exe": "gui", "yasbrutalist.exe": "cli",
                                        "_internal/yasbrutalist/shell/manifest.json": "{}"}))
            return path
        with mock.patch.object(updates, "download", side_effect=download), mock.patch.object(
                updates, "distribution", return_value="portable"):
            exe = updates.prepare_manager(tag, self.root)
            self.assertEqual(exe.read_text(), "gui")
            self.assertRaisesRegex(ValueError, "already exists", updates.prepare_manager, tag, self.root)
        with mock.patch.object(updates, "download", side_effect=download), mock.patch.object(
                updates, "distribution", return_value="setup"):
            self.assertTrue(updates.prepare_manager(tag).is_file())

    def test_window(self):
        app = gui.QApplication.instance() or gui.QApplication([])
        app.setStyleSheet(gui.STYLE)
        def wait():
            QTest.qWait(40)
            for _ in range(300):
                if win.job is None:
                    return
                QTest.qWait(25)
            self.fail("Manager worker timed out")
        with mock.patch.object(manager, "health", return_value={"state":"Stopped","processes":[]}), \
                mock.patch.object(gui.QMessageBox, "warning") as warnings:
            win = gui.Manager(str(self.target), str(self.backups))
            win.show()
            wait()
            self.assertEqual(win.apply_btn.text(), "Install shell")
            win.ask = lambda *args: True
            win.apply_btn.click()
            wait()
            self.assertTrue((self.target / "config.yaml").is_file())
            win.backup()
            wait()
            self.assertEqual(win.table.rowCount(), 1)
            (self.target / "config.yaml").write_text("other")
            win.restore()
            wait()
            self.assertTrue((self.target / "config.yaml").read_text(encoding="utf8").startswith("# Yasbrutalist"))
            with mock.patch.object(updates, "stable", return_value="v999.0.0"):
                win.check()
                wait()
            self.assertTrue(win.install_latest.isEnabled())
            self.assertTrue(win.upgrade.isEnabled())
            self.assertIn("Manager update", win.manager_badge.text())
            self.assertIn("v999.0.0", win.manager_status_pill.text())
            self.assertEqual(win.tab_buttons[2].text(), "Updates •")
            with mock.patch.object(updates, "stable", return_value="v" + cli.bundled_version()):
                win.check()
                wait()
            self.assertFalse(win.upgrade.isEnabled())
            self.assertIn("Up to date", win.manager_badge.text())
            self.assertEqual(win.manager_status_pill.text(), "Up to date")
            self.assertEqual(win.tab_buttons[2].text(), "Updates")
            win.select_page(3)
            wait()
            self.assertGreaterEqual(win.tools_table.rowCount(), 10)
            warnings.assert_not_called()
            win.close()

    def test_manager_auto_update_indicator(self):
        app = gui.QApplication.instance() or gui.QApplication([])
        app.setStyleSheet(gui.STYLE)
        def wait(win):
            QTest.qWait(40)
            for _ in range(300):
                if win.job is None and win.update_job is None:
                    return
                QTest.qWait(25)
            self.fail("Manager background worker timed out")
        with mock.patch.object(manager, "health", return_value={"state": "Stopped", "processes": []}), \
                mock.patch.object(updates, "stable", return_value="v999.1.0"), \
                mock.patch.object(gui.QMessageBox, "warning") as warnings:
            win = gui.Manager(str(self.target), str(self.backups), auto_check=True)
            win.show()
            wait(win)
            self.assertIn("v999.1.0", win.manager_badge.text())
            self.assertEqual(win.manager_badge.property("tone"), "primary")
            self.assertEqual(win.tab_buttons[2].text(), "Updates •")
            self.assertTrue(win.upgrade.isEnabled())
            warnings.assert_not_called()
            win.close()


if __name__ == "__main__":
    unittest.main()
