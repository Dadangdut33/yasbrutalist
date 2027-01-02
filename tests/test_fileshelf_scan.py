import base64
import json
import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "shell" / "BrutShell" / "scripts" / "fileshelf_scan.ps1"


def run_scan(cfg: dict, cache_path: Path | None = None, have_cached: bool = False, force: bool = False) -> dict:
    b64 = base64.b64encode(json.dumps(cfg, separators=(",", ":")).encode("utf-8")).decode("ascii")
    args = [
        "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
        "-File", str(SCRIPT), "-ConfigBase64", b64,
    ]
    if cache_path is not None:
        args.extend(["-CachePath", str(cache_path)])
    if have_cached:
        args.append("-HaveCached")
    if force:
        args.append("-Force")
    proc = subprocess.run(args, capture_output=True, text=True, timeout=20, check=True)
    lines = [ln.strip() for ln in proc.stdout.splitlines() if ln.strip().startswith("{")]
    assert lines, f"No JSON output. stdout={proc.stdout!r} stderr={proc.stderr!r}"
    return json.loads(lines[-1])


class FileShelfScanTests(unittest.TestCase):
    def test_unlimited_scan_and_per_subfolder_selection(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            deep = root.joinpath(*(["a"] * 17))
            deep.mkdir(parents=True)
            for folder in (root, deep, deep.parent):
                for i in range(6):
                    path = folder / f"{i}.txt"
                    path.touch()
                    os.utime(path, (1700000000+i, 1700000000+i))
            cfg = {"categories":[{"id":"test","path":td}], "maxDepth":0, "maxPerCategory":0}
            self.assertEqual(len(run_scan(cfg)["items"]), 18)
            both = dict(cfg, categories=cfg["categories"] + [dict(id="other",path=td,options=dict(maxDepth=1,maxPerCategory=10))])
            self.assertEqual([c["count"] for c in run_scan(both)["categories"]],[18,6])
            data = run_scan(dict(cfg, maxPerSubfolder=2, maxPerCategory=10))
            self.assertEqual(data["categories"][0]["count"], 10)
            times = [i["mtime"] for i in data["items"]]
            self.assertEqual(times, sorted(times, reverse=True))
            self.assertEqual(sorted(i["name"] for i in data["items"] if i["tag"]),
                             ["4.txt", "4.txt", "5.txt", "5.txt"])

    def test_deep_subfolders_high_limits_and_mtime_cache_invalidation(self):
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            dl = base / "Downloads"
            ss = base / "Screenshots"
            deep = dl / "a" / "b" / "c" / "d" / "e" / "f" / "g" / "h"
            deep.mkdir(parents=True)
            ss.mkdir(parents=True)
            (dl / "root.pdf").write_text("root", encoding="utf-8")
            (deep / "deep_shot.png").write_bytes(b"\x89PNG\r\n\x1a\n")
            (ss / "cap1.png").write_bytes(b"\x89PNG\r\n\x1a\n")
            cache = base / "fileshelf-cache.json"

            cfg = {
                "categories": [
                    {"id": "downloads", "name": "Downloads", "path": str(dl), "icon": "\ue896", "tone": "sky"},
                    {"id": "screenshots", "name": "Screenshots", "path": str(ss), "icon": "\ue722", "tone": "pink"},
                ],
                "maxPerCategory": 1000,
                "maxDepth": 10,
                "showHidden": False,
                "defaultView": "recent",
            }

            cold = run_scan(cfg, cache_path=cache)
            self.assertTrue(cold["ok"])
            self.assertFalse(cold["cached"])
            self.assertEqual(len(cold["categories"]), 2)
            self.assertEqual(len(cold["items"]), 3)
            deep_item = next(it for it in cold["items"] if it["name"] == "deep_shot.png")
            self.assertEqual(deep_item["tag"], "a/b/c/d/e/f/g/h")
            self.assertTrue(cache.exists())
            self.assertTrue(Path(str(cache) + ".meta").exists())
            self.assertGreater(cold.get("cacheBytes", 0), 0)

            warm_unchanged = run_scan(cfg, cache_path=cache, have_cached=True)
            self.assertTrue(warm_unchanged["ok"])
            self.assertTrue(warm_unchanged["cached"])
            self.assertTrue(warm_unchanged["unchanged"])
            self.assertGreater(warm_unchanged.get("cacheBytes", 0), 0)

            warm_stream = run_scan(cfg, cache_path=cache, have_cached=False)
            self.assertTrue(warm_stream["ok"])
            self.assertTrue(warm_stream["cached"])
            self.assertEqual(len(warm_stream["items"]), 3)

            # Adding a new file mutates NTFS directory mtime and automatically invalidates cache
            time.sleep(0.05)
            new_file = ss / "cap2.png"
            new_file.write_bytes(b"\x89PNG\r\n\x1a\n")
            os.utime(ss, None)

            refreshed = run_scan(cfg, cache_path=cache, have_cached=True)
            self.assertTrue(refreshed["ok"])
            self.assertFalse(refreshed.get("unchanged", False))
            self.assertFalse(refreshed["cached"])
            self.assertEqual(len(refreshed["items"]), 4)

            # -ClearCache deletes both cache and .meta files and reports 0 bytes
            clr_proc = subprocess.run(
                [
                    "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                    "-File", str(SCRIPT), "-ClearCache", "-CachePath", str(cache),
                ],
                capture_output=True, text=True, timeout=20, check=True,
            )
            clr_lines = [ln.strip() for ln in clr_proc.stdout.splitlines() if ln.strip().startswith("{")]
            self.assertTrue(clr_lines)
            clr = json.loads(clr_lines[-1])
            self.assertTrue(clr["ok"])
            self.assertTrue(clr["cleared"])
            self.assertEqual(clr["cacheBytes"], 0)
            self.assertFalse(cache.exists())
            self.assertFalse(Path(str(cache) + ".meta").exists())


if __name__ == "__main__":
    unittest.main()
