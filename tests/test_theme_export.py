import base64
import json
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "shell/BrutShell/scripts/theme_export.ps1"


def encode(value):
    return base64.b64encode(json.dumps(value, ensure_ascii=False).encode()).decode()


def luminance(color):
    rgb = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in rgb]
    return sum(v * weight for v, weight in zip(linear, (.2126, .7152, .0722)))


class DiscordExportTests(unittest.TestCase):
    def test_contrast_and_unread_markers(self):
        palettes = [
            {},
            {"paper": "#131D23", "yellow": "#B5C9D7", "text": "#DAE4EC", "onFill": "#121016"},
            {"yellow": "#171C22", "accent": "#554499", "green": "#004422", "coral": "#FFB4AB"},
        ]
        with tempfile.TemporaryDirectory() as tmp:
            paths = {app: str(Path(tmp) / "東京" / f"{app}.css")
                     for app in ("vencord", "equicord", "vesktop", "betterDiscord")}
            for palette in palettes:
                result = subprocess.run([
                    "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                    "-File", str(SCRIPT), "-Action", "export", "-Targets", ",".join(paths),
                    "-CustomPathsBase64", encode(paths), "-ThemeBase64", encode(palette),
                ], check=True, capture_output=True, timeout=20)
                self.assertTrue(all(entry["ok"] for entry in json.loads(result.stdout)["results"]))
                styles = {Path(path).read_text(encoding="utf8") for path in paths.values()}
                self.assertEqual(len(styles), 1)
                css = styles.pop()
                title = css.split('section[class*="title_"][class*="themed_"]', 1)[1].split("}", 1)[0]
                self.assertIn("--__header-bar-background: var(--yb-face) !important;", title)
                self.assertIn("background: var(--yb-face) !important;", title)
                panel = css.split('section[class*="panels_"]', 1)[1].split("}", 1)[0]
                self.assertIn("inset-inline: var(--yb-panel-gap) !important;", panel)
                self.assertIn("width: auto !important;", panel)
                self.assertIn("margin: 0 !important;", panel)
                self.assertIn('[class*="membersWrap_"] [class*="container_"]:has(> :is([class*="infoSection_"]', css)
                self.assertNotIn('[class*="membersWrap_"], [class*="members_"]', css)
                settings = css.split('[class*="standardSidebarView_"]', 1)[1].split("\n}", 1)[0]
                self.assertIn('[class*="sidebarRegion_"]', settings)
                self.assertIn('[aria-selected="true"]', settings)
                self.assertIn("color: var(--yb-on-accent)", settings)
                self.assertIn('[class*="selectedGameCheck_"]', settings)
                self.assertIn('[class*="guildInviteContainer_"]', settings)
                reactions = css.split('[class*="reactions_"] {', 1)[1].split("\n}", 1)[0]
                self.assertIn("background: var(--yb-face)", reactions)
                self.assertNotIn("--yb-yellow", reactions)
                count = reactions.split('[class*="reactionMe_"] [class*="reactionCount_"]', 1)[1].split("}", 1)[0]
                self.assertIn("background: var(--yb-accent)", count)
                self.assertIn("color: var(--yb-on-accent)", count)
                self.assertIn('[class*="permissionsForm_"]:has([class*="passthrough_"])', settings)
                choices = settings.split('[class*="group_"]:has(> [class*="passthrough_"])', 1)[1]
                for choice, tone in (("deny", "coral"), ("passthrough", "accent"), ("allow", "green")):
                    rule = choices.split(f'& > [class*="{choice}_"]', 1)[1].split("}", 1)[0]
                    self.assertIn(f"--yb-choice: var(--yb-{tone})", rule)
                    self.assertIn(f"--yb-on-choice: var(--yb-on-{tone})", rule)
                self.assertIn('[aria-checked="true"]', choices)
                self.assertIn("color: var(--yb-on-choice)", choices)
                colors = dict(re.findall(r"--yb-([a-z-]+): (#[0-9A-F]{6});", css))
                for fill in ("yellow", "accent", "green", "coral", "paper"):
                    fg = "link" if fill == "paper" else "on-" + fill
                    low, high = sorted(map(luminance, (colors[fill], colors[fg])))
                    self.assertGreaterEqual((high + .05) / (low + .05), 4.5, fill)
                self.assertNotRegex(css, r'(?m)^\[class\*="unread_"\]\s*\{')
                self.assertIn('[class*="containerDefault_"] [class*="unread_"]', css)
                self.assertRegex(css, r'\[role="tooltip"\].* :is\(div, span,[^{]+\{\s*color: var\(--yb-on-yellow\)')

    def test_independent_exports_resolve_original_palette(self):
        theme = {"accent": "#112233", "pink": "#ABCDEF", "exportColors": {
            "vencord": {"accent": "pink", "pink": "accent", "paper": "#010203"},
        }}
        with tempfile.TemporaryDirectory() as tmp:
            paths = {app: str(Path(tmp) / f"{app}.css") for app in ("vencord", "vesktop")}
            subprocess.run([
                "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                "-File", str(SCRIPT), "-Action", "export", "-Targets", ",".join(paths),
                "-CustomPathsBase64", encode(paths), "-ThemeBase64", encode(theme),
            ], check=True, capture_output=True, timeout=20)
            changed, original = [Path(p).read_text(encoding="utf8") for p in paths.values()]
            self.assertIn("--yb-accent: #ABCDEF;", changed)
            self.assertIn("--yb-pink: #112233;", changed)
            self.assertIn("--yb-paper: #010203;", changed)
            self.assertIn("--yb-accent: #112233;", original)
            self.assertNotIn("--yb-paper: #010203;", original)
