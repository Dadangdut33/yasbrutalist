"""Release tooling tests use a disposable checkout. No network or live YASB access."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from scripts import release


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.files = ["manifest.json", "changelog.json", "pyproject.toml", "yasbrutalist/__init__.py"]
        for name in self.files:
            path = self.root / name
            path.parent.mkdir(exist_ok=True)
            shutil.copyfile(release.ROOT / name, path)
        self.original = self.read_json("changelog.json")

    def read_json(self, name):
        return json.loads((self.root / name).read_text(encoding="utf-8"))

    def test_version_selection(self):
        for target, expected in [("patch", "1.2.4"), ("minor", "1.3.0"), ("major", "2.0.0")]:
            self.assertEqual(release.next_version("1.2.3", target), (expected, expected))
        self.assertEqual(release.next_version("1.2.3", "v2.0.0-rc.1"), ("2.0.0-rc.1", "2.0.0rc1"))
        with self.assertRaises(ValueError):
            release.next_version("1.2.3", "01.0.0")

    def test_preview_and_validation_do_not_write(self):
        def snapshot():
            return [(self.root / f).read_bytes() for f in self.files]

        before = snapshot()
        release.set_version(self.root, "patch", dry_run=True)
        self.assertEqual(before, snapshot())
        (self.root / "pyproject.toml").write_text("[project]\n", encoding="utf-8")
        before = snapshot()
        with self.assertRaises(ValueError):
            release.set_version(self.root, "patch")
        self.assertEqual(before, snapshot())

    def test_version_and_tagged_notes(self):
        version = "99.12.3-rc.1"
        release.set_version(self.root, "v" + version, changes=["Pick a screen for each bar."])
        log = self.read_json("changelog.json")
        self.assertEqual(log["current"], version)
        self.assertEqual(log["releases"][1:], self.original["releases"])
        manifest = self.read_json("manifest.json")
        self.assertEqual(manifest["shellVersion"], version)
        self.assertEqual(manifest["version"], len(log["releases"]))
        self.assertEqual(manifest["released"], log["releases"][0]["date"])
        for name in self.files[2:]:
            self.assertIn('"99.12.3rc1"', (self.root / name).read_text(encoding="utf-8"))
        body = release.notes(log, version, "example/shell")
        self.assertIn("example/shell.git@v99.12.3-rc.1", body)
        for suffix in ("setup.exe", "portable.zip"):
            self.assertIn(f"/download/v{version}/yasbrutalist-v{version}-{suffix}", body)
        self.assertIn("install --reload", body)
        self.assertIn("update --reload", body)
        self.assertIn("/compare/v" + self.original["current"] + "...v" + version, body)
        self.assertIn("Pick a screen for each bar.", body)
        first = release.notes(log, "v0.1.0", "example/shell")
        self.assertIn("Neobrutal", first)
        self.assertNotIn("/compare/", first)
        self.assertNotIn("Pick a screen for each bar.", first)

    def test_missing_or_blank_changelog_is_rejected(self):
        release.set_version(self.root, "patch")
        log = self.read_json("changelog.json")
        with self.assertRaises(ValueError):
            release.notes(log, log["current"], release.REPO)
        with self.assertRaises(ValueError):
            release.notes(log, "v99.0.0", release.REPO)

    def test_history_starts_after_previous_tag(self):
        def git(*args):
            subprocess.run(["git", "-c", "user.name=Test", "-c", "user.email=test@example.org",
                            "-c", "commit.gpgSign=false", "-c", "tag.gpgSign=false", *args],
                           cwd=self.root, check=True, capture_output=True)

        git("init")
        git("commit", "--allow-empty", "-m", "Unreleased development history")
        git("tag", "v" + self.original["current"])
        git("commit", "--allow-empty", "-m", "Choose a separate layout for each monitor")
        release.set_version(self.root, "minor")
        entry = self.read_json("changelog.json")["releases"][0]
        self.assertEqual(entry["highlights"][0]["items"], ["Choose a separate layout for each monitor"])

    def test_notes_with_assets_dir_renders_terminal_before_tables_and_sha256(self):
        version = "99.2.0"
        tag = f"v{version}"
        release.set_version(self.root, tag, changes=["Categorized Settings sidebar."])
        log = self.read_json("changelog.json")
        assets_dir = self.root / "dist"
        assets_dir.mkdir()
        sample_files = {
            f"yasbrutalist-{tag}-setup.exe": b"installer-payload" * 100,
            f"yasbrutalist-{tag}-portable.zip": b"portable-payload" * 80,
            f"yasbrutalist-{tag}.zip": b"bundle-payload" * 50,
            f"yasbrutalist-{version}-py3-none-any.whl": b"wheel-payload" * 30,
            f"yasbrutalist-{version}.tar.gz": b"sdist-payload" * 30,
        }
        for fname, payload in sample_files.items():
            (assets_dir / fname).write_bytes(payload)

        body = release.notes(log, tag, "example/shell", assets_dir=assets_dir)
        # Terminal install instructions (yasbc addons + uvx/pipx) must appear BEFORE the Downloads tables
        install = "yasbc addons install https://github.com/example/shell"
        self.assertIn(install, body.splitlines())
        self.assertNotIn(install + " --force", body)
        yasbc_pos = body.index(install)
        term_pos = body.index("### Alternative — Terminal CLI")
        dl_pos = body.index(f"## Downloads — {tag}")
        table_pos = body.index("| File | Description | Size | SHA256 |")
        self.assertLess(yasbc_pos, term_pos)
        self.assertLess(term_pos, dl_pos)
        self.assertLess(dl_pos, table_pos)
        self.assertIn("### Windows Manager & Shell Bundle", body)
        self.assertIn("### Python Package (uvx / pipx / pip)", body)
        for fname, payload in sample_files.items():
            expected_sha = release._sha256(assets_dir / fname)
            self.assertIn(f"[{fname}](https://github.com/example/shell/releases/download/{tag}/{fname})", body)
            self.assertIn(f"`{expected_sha}`", body)


