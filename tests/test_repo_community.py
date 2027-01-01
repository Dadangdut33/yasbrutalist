import http.server
import json
import subprocess
import tempfile
import threading
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "shell" / "BrutShell" / "scripts" / "repo_community.ps1"
PS = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", str(SCRIPT)]


def run_script(*args: str) -> dict:
    proc = subprocess.run(PS + list(args), capture_output=True, text=True, encoding="utf-8", timeout=20)
    if proc.returncode != 0:
        raise AssertionError(f"Exit {proc.returncode}: {proc.stderr}\n{proc.stdout}")
    for line in reversed(proc.stdout.splitlines()):
        if line.strip().startswith("{"):
            return json.loads(line.strip())
    raise AssertionError(f"No JSON line in stdout: {proc.stdout!r}")


class _MockGitHubHandler(http.server.BaseHTTPRequestHandler):
    contributions = 55
    paths: list[str] = []

    def log_message(self, format, *args):
        return

    def do_GET(self):
        self.paths.append(self.path)
        if self.path == "/repos/owner/repo":
            payload = {"full_name": "owner/repo", "stargazers_count": 42, "forks_count": 7}
            self._send_json(200, payload)
        elif self.path.startswith("/repos/owner/repo/contributors"):
            if self.contributions is None:
                self._send_json(503, {"message": "Try again"})
                return
            payload = [
                {"login": "alice", "avatar_url": "https://example.test/a.png", "contributions": self.contributions, "html_url": "https://github.com/alice"},
                {"login": "dependabot[bot]", "avatar_url": "https://example.test/b.png", "contributions": 10, "html_url": "https://github.com/apps/dependabot"},
                {"login": "bob", "avatar_url": "https://example.test/bob.png", "contributions": 12, "html_url": "https://github.com/bob"},
            ]
            self._send_json(200, payload)
        else:
            self._send_json(404, {"message": "Not Found"})

    def _send_json(self, code: int, body):
        raw = json.dumps(body).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)


class RepoCommunityTests(unittest.TestCase):
    def test_live_fetch_cache_and_offline_fallback_with_non_ascii_path(self):
        _MockGitHubHandler.paths = []
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), _MockGitHubHandler)
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with tempfile.TemporaryDirectory() as tmp:
                cache = Path(tmp) / "cache 東京" / "repo-community-cache.json"
                # 1. Live fetch populates cache and filters bots
                res = run_script("-Repo", "owner/repo", "-CachePath", str(cache), "-ApiBase", f"http://127.0.0.1:{port}")
                self.assertTrue(res["ok"])
                self.assertFalse(res["cached"])
                self.assertFalse(res["offline"])
                self.assertEqual(res["starCount"], 42)
                self.assertEqual(res["forkCount"], 7)
                self.assertEqual([c["login"] for c in res["contributors"]], ["alice", "bob"])
                self.assertEqual([c["contributions"] for c in res["contributors"]], [55, 12])
                self.assertIn("s=64", res["contributors"][0]["avatarUrl"])
                self.assertEqual(_MockGitHubHandler.paths, [
                    "/repos/owner/repo", "/repos/owner/repo/contributors?per_page=30",
                ])
                self.assertNotIn("stargazers", res)
                self.assertEqual(json.loads(cache.read_text(encoding="utf-8-sig")), res)

                # 2. Fresh cache returns immediately even when API is unreachable
                cached = run_script("-Repo", "owner/repo", "-CachePath", str(cache), "-ApiBase", "http://127.0.0.1:1")
                self.assertTrue(cached["ok"])
                self.assertTrue(cached["cached"])
                self.assertFalse(cached["offline"])
                self.assertEqual(cached["starCount"], 42)
                self.assertEqual(len(cached["contributors"]), 2)

                args = ["-Repo", "owner/repo", "-CachePath", str(cache), "-ApiBase", f"http://127.0.0.1:{port}"]
                try:
                    _MockGitHubHandler.contributions = 56
                    refreshed = run_script(*args, "-Force")
                    self.assertFalse(refreshed["cached"])
                    self.assertEqual(refreshed["contributors"][0]["contributions"], 56)
                    saved = cache.read_bytes()
                    _MockGitHubHandler.contributions = None
                    partial = run_script(*args, "-Force")
                    self.assertTrue(partial["cached"])
                    self.assertEqual(partial["contributors"], refreshed["contributors"])
                    self.assertEqual(cache.read_bytes(), saved)
                finally:
                    _MockGitHubHandler.contributions = 55

                # 3. Stale/forced fetch while offline falls back cleanly to stale cache
                stale = run_script("-Repo", "owner/repo", "-CachePath", str(cache), "-Force", "-ApiBase", "http://127.0.0.1:1")
                self.assertTrue(stale["ok"])
                self.assertTrue(stale["cached"])
                self.assertTrue(stale["offline"])
                self.assertEqual(stale["starCount"], 42)
                self.assertNotIn("stargazers", stale)

                # 4. Offline with no cache returns clean ok=False, offline=True
                empty_cache = Path(tmp) / "empty 東京" / "missing.json"
                offline = run_script("-Repo", "owner/repo", "-CachePath", str(empty_cache), "-ApiBase", "http://127.0.0.1:1")
                self.assertFalse(offline["ok"])
                self.assertTrue(offline["offline"])
                self.assertEqual(offline["contributors"], [])
                self.assertNotIn("stargazers", offline)
        finally:
            server.shutdown()
            server.server_close()

    def test_old_cache_keeps_count_without_returning_accounts(self):
        with tempfile.TemporaryDirectory() as tmp:
            cache = Path(tmp) / "community.json"
            cache.write_text(json.dumps({
                "ok": True, "repo": "owner/repo", "fetchedAt": int(time.time() * 1000),
                "contributors": [{"login": "alice"}], "starCount": 7,
                "stargazers": [{"login": "fan"}], "stargazersAuthRequired": True,
            }), encoding="utf-8")
            result = run_script("-Repo", "owner/repo", "-CachePath", str(cache), "-ApiBase", "http://127.0.0.1:1")
            self.assertTrue(result["cached"])
            self.assertFalse(result["offline"])
            self.assertEqual(result["starCount"], 7)
            self.assertEqual(result["contributors"], [{"login": "alice"}])
            self.assertNotIn("stargazers", result)
            self.assertNotIn("stargazersAuthRequired", result)


if __name__ == "__main__":
    unittest.main()
