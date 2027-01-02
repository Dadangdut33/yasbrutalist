"""End-to-end tests for the Yasbrutalist pipx/uvx installer CLI."""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from yasbrutalist import cli  # noqa: E402


class TestYasbrutalistCLI(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.base = Path(self._tmp.name)
        self.target = self.base / "yasb-config"
        self.backups = self.base / "backups"

    def tearDown(self) -> None:
        self._tmp.cleanup()

    def test_version_compare(self) -> None:
        self.assertEqual(cli.compare_versions("v1.0.0", "1.0"), 0)
        self.assertEqual(cli.compare_versions("v1.1.0", "1.0"), 1)
        self.assertEqual(cli.compare_versions("v0.9.9", "1.0"), -1)
        self.assertIsNone(cli.compare_versions("v2.0.0-beta.1", "1.0"))

    def test_fresh_install_and_update_preserves_config(self) -> None:
        rc = cli.main(["install", "--target", str(self.target), "--backup-dir", str(self.backups)])
        self.assertEqual(rc, 0)
        self.assertTrue((self.target / "config.yaml").is_file())
        self.assertTrue((self.target / "manifest.json").is_file())
        self.assertTrue((self.target / "layouts" / "neobrutal.qml").is_file())
        self.assertTrue((self.target / "shell" / "BrutShell" / "pages" / "Widgets" / "WidgetsPage.qml").is_file())

        # Repeat run should report already up to date with no backups needed
        rc2 = cli.main(["update", "--target", str(self.target), "--backup-dir", str(self.backups)])
        self.assertEqual(rc2, 0)
        self.assertEqual(cli.list_backups(self.backups), [])

        # Customize user config and tamper with one shell file -> update preserves config, backs up shell file
        user_cfg = (self.target / "config.yaml").read_text(encoding="utf-8") + "# user custom marker\n"
        (self.target / "config.yaml").write_text(user_cfg, encoding="utf-8")
        target_qml = self.target / "layouts" / "FrameArc.qml"
        target_qml.write_text("// old version\n", encoding="utf-8")

        rc3 = cli.main(["update", "--target", str(self.target), "--backup-dir", str(self.backups)])
        self.assertEqual(rc3, 0)
        self.assertEqual((self.target / "config.yaml").read_text(encoding="utf-8"), user_cfg)
        self.assertNotEqual(target_qml.read_text(encoding="utf-8"), "// old version\n")

        backups = cli.list_backups(self.backups)
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0]["meta"]["kind"], "update")
        self.assertIn("layouts/FrameArc.qml", backups[0]["meta"]["files"])

    def test_shell_clean_sync_preserves_custom_widgets(self) -> None:
        args = ["--target", str(self.target), "--backup-dir", str(self.backups)]
        self.assertEqual(cli.main(["install", *args]), 0)
        old = self.target / "shell/BrutShell/pages/WidgetsPage.qml"
        old_daemon = self.target / "shell/BrutShell/scripts/backdrop_daemon.ps1"
        custom_widget = self.target / "widgets/UserCustom/Custom.qml"
        custom_widget.parent.mkdir(parents=True, exist_ok=True)
        old.write_text("previous page")
        old_daemon.write_text("previous daemon")
        custom_widget.write_text("local widget")
        self.assertEqual(cli.main(["update", "--dry-run", *args]), 0)
        self.assertTrue(old.is_file() and old_daemon.is_file())
        self.assertEqual(cli.main(["update", *args]), 0)
        self.assertFalse(old.exists())
        self.assertFalse(old_daemon.exists())
        self.assertEqual(custom_widget.read_text(), "local widget")
        self.assertTrue((old.parent / "Widgets/WidgetsPage.qml").is_file())
        self.assertTrue((self.target / "shell/BrutShell/scripts/shell_daemon.ps1").is_file())
        backup, = cli.list_backups(self.backups)
        self.assertIn(old.relative_to(self.target).as_posix(), backup["meta"]["files"])
        self.assertIn(old_daemon.relative_to(self.target).as_posix(), backup["meta"]["files"])

    def test_replace_other_shell_backs_up_and_restores(self) -> None:
        # Simulate another shell installed in the YASB config directory
        self.target.mkdir(parents=True)
        (self.target / "config.yaml").write_text("theme: other-shell\nbars: {}\n", encoding="utf-8")
        (self.target / "styles.css").write_text("body { color: red; }\n", encoding="utf-8")
        (self.target / "manifest.json").write_text(json.dumps({"id": "other.shell", "title": "Other Shell", "version": 2}), encoding="utf-8")
        (self.target / "widgets" / "OtherWidget").mkdir(parents=True)
        (self.target / "widgets" / "OtherWidget" / "Other.qml").write_text("// other\n", encoding="utf-8")
        (self.target / "yasb.log").write_text("runtime log should not be backed up\n", encoding="utf-8")

        # Update refuses to overwrite a different shell
        rc_upd = cli.main(["update", "--target", str(self.target), "--backup-dir", str(self.backups)])
        self.assertEqual(rc_upd, 2)

        # Install --replace backs up entire old shell and installs Yasbrutalist cleanly
        rc_rep = cli.main(["install", "--replace", "--target", str(self.target), "--backup-dir", str(self.backups)])
        self.assertEqual(rc_rep, 0)
        self.assertEqual(cli.inspect_target(self.target)["kind"], "yasbrutalist")
        self.assertFalse((self.target / "styles.css").exists())
        self.assertFalse((self.target / "widgets" / "OtherWidget").exists())
        self.assertTrue((self.target / "yasb.log").is_file())

        backups = cli.list_backups(self.backups)
        self.assertEqual(len(backups), 1)
        meta = backups[0]["meta"]
        self.assertEqual(meta["kind"], "replace")
        self.assertEqual(meta["previousShell"], "Other Shell")
        self.assertIn("styles.css", meta["files"])
        self.assertIn("widgets/OtherWidget/Other.qml", meta["files"])
        self.assertNotIn("yasb.log", meta["files"])

        # Restore latest backup brings back the exact previous shell
        rc_res = cli.main(["restore", "--latest", "--yes", "--target", str(self.target), "--backup-dir", str(self.backups)])
        self.assertEqual(rc_res, 0)
        self.assertEqual(cli.inspect_target(self.target)["kind"], "other")
        self.assertTrue((self.target / "styles.css").is_file())
        self.assertTrue((self.target / "widgets" / "OtherWidget" / "Other.qml").is_file())
        self.assertFalse((self.target / "shell" / "BrutShell").exists())

    def test_check_update_json(self) -> None:
        cli.main(["install", "--target", str(self.target), "--backup-dir", str(self.backups)])
        version = cli.bundled_version()
        next_tag = f"v{int(version.split('.')[0]) + 1}.0.0"
        fake_release = {"ok": True, "status": 200, "tag": next_tag, "url": f"https://github.com/Dadangdut33/yasbrutalist/releases/tag/{next_tag}"}
        with mock.patch.object(cli, "fetch_latest_release", return_value=fake_release):
            from io import StringIO
            buf = StringIO()
            with mock.patch("sys.stdout", buf):
                rc = cli.main(["check", "--target", str(self.target), "--json"])
            self.assertEqual(rc, 0)
            data = json.loads(buf.getvalue())
            self.assertEqual(data["installedKind"], "yasbrutalist")
            self.assertEqual(data["installedVersion"], version)
            self.assertIn(f'version = "{cli.__version__}"', (ROOT / "pyproject.toml").read_text(encoding="utf8").splitlines())
            self.assertEqual(data["remoteStatus"], "unknown" if "-" in version else "update-available")
            self.assertEqual(data["latestRelease"], next_tag)
            self.assertEqual(data["localPendingFiles"], 0)

    def test_uvx_wheel_install(self) -> None:
        # A cached uvx build from ROOT can predate QML-only changes at this version.
        subprocess.run(["uv", "build", "--wheel", "--out-dir", str(self.base), str(ROOT)],
                       check=True, timeout=120)
        wheel, = self.base.glob("*.whl")
        proc = subprocess.run(
            ["uvx", "--from", str(wheel), "yasbrutalist", "install", "--replace",
             "--target", str(self.target), "--backup-dir", str(self.backups)],
            capture_output=True,
            text=True,
            timeout=120,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
        self.assertTrue((self.target / "shell" / "BrutShell" / "pages" / "Widgets" / "WidgetsPage.qml").is_file())
        self.assertTrue((self.target / "shell" / "BrutKit" / "components" / "ConfirmDialog.qml").is_file())
        self.assertTrue((self.target / "shell" / "BrutShell" / "desktop" / "Grid" / "DesktopGrid.qml").is_file())


if __name__ == "__main__":
    unittest.main()
