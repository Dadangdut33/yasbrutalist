"""Prepare a version or render the same release notes used by GitHub Actions."""

import argparse
from datetime import date
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
VERSION = re.compile(
    r"v?((?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*))(?:-(alpha|beta|rc)\.?(\d+))?"
)
REPO = "Dadangdut33/yasbrutalist"


def parse_version(value):
    match = VERSION.fullmatch(value)
    if not match:
        raise ValueError(
            "Expected X.Y.Z or vX.Y.Z, optionally followed by -alpha.N, -beta.N or -rc.N"
        )
    base, stage, number = match.groups()
    python_version = base
    if stage:
        python_version += {"alpha": "a", "beta": "b", "rc": "rc"}[stage] + str(
            int(number)
        )
    return value.removeprefix("v"), python_version


def next_version(current, target):
    if target in ("major", "minor", "patch"):
        parts = list(map(int, current.split("-")[0].split(".")))
        i = ("major", "minor", "patch").index(target)
        parts[i] += 1
        target = ".".join(map(str, parts[: i + 1] + [0] * (2 - i)))
    return parse_version(target)


def changes_since(root, tag):
    # Only collect changes since a real tag. Never use the full development history.
    if not (root / ".git").exists():
        return []
    ref = f"refs/tags/{tag}"
    if subprocess.run(
        ["git", "show-ref", "--quiet", "--verify", ref], cwd=root
    ).returncode:
        return []
    output = subprocess.check_output(
        ["git", "log", "--no-merges", "--reverse", "--format=%s", f"{ref}..HEAD"],
        cwd=root,
        encoding="utf-8",
    )
    return list(dict.fromkeys(line for line in output.splitlines() if line.strip()))


def set_version(root, target, dry_run=False, changes=None):
    files = (
        "manifest.json",
        "changelog.json",
        "pyproject.toml",
        "yasbrutalist/__init__.py",
    )
    original = {name: (root / name).read_bytes() for name in files}
    manifest = json.loads(original["manifest.json"])
    log = json.loads(original["changelog.json"])
    current = manifest["shellVersion"]
    if not target:
        print(current)
        return
    version, package = next_version(current, target)
    if version == current:
        print(f"Already at v{version}")
        return
    if log["current"] != current or log["releases"][0]["version"] != current:
        raise ValueError("The manifest and current changelog entry disagree")
    if any(entry["version"] == version for entry in log["releases"]):
        raise ValueError(f"v{version} already has a changelog entry")
    items = changes or changes_since(root, "v" + current)
    today = date.today().isoformat()
    log["current"] = version
    log["releases"].insert(
        0,
        {
            "version": version,
            "tag": "v" + version,
            "date": today,
            "title": f"What’s new in v{version}",
            "highlights": [{"category": f"Changes since v{current}", "items": items}],
        },
    )
    next_addon_ver = max(int(manifest.get("version") or 0) + 1, len(log["releases"]))
    manifest.update(version=next_addon_ver, shellVersion=version, released=today)
    updated = {
        "manifest.json": json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        "changelog.json": json.dumps(log, ensure_ascii=False, indent=2) + "\n",
    }
    for name, key in (
        ("pyproject.toml", "version"),
        ("yasbrutalist/__init__.py", "__version__"),
    ):
        text = original[name].decode().replace("\r\n", "\n")
        updated[name], count = re.subn(
            rf'(?m)^{key}\s*=\s*"[^"]+"$', f'{key} = "{package}"', text
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key} field in {name}")

    print(
        f"{'Preview' if dry_run else 'Setting'} v{current} -> v{version} (Python {package})"
    )
    print("Files:", ", ".join(files))
    print(
        f"Review {len(items)} changelog item(s)."
        if items
        else "Fill in the empty changelog entry before publishing."
    )
    if dry_run:
        return
    written = []
    try:
        for name, text in updated.items():
            if b"\r\n" in original[name]:
                text = text.replace("\n", "\r\n")
            (root / name).write_bytes(text.encode())
            written.append(name)
    except OSError:
        for name in written:
            (root / name).write_bytes(original[name])
        raise


def _human_size(num_bytes):
    if num_bytes >= 1_000_000:
        return f"{num_bytes / 1_000_000:.2f} MB"
    if num_bytes >= 1_000:
        return f"{num_bytes / 1_000:.1f} KB"
    return f"{num_bytes} B"


def _sha256(file_path):
    digest = hashlib.sha256()
    with file_path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _describe_asset(filename):
    low = filename.lower()
    if low.endswith("-setup.exe") or low.endswith(".exe"):
        return (
            "windows",
            "Windows Installer (Recommended) — Installs Yasbrutalist Manager GUI & CLI",
            0,
        )
    if "portable" in low and low.endswith(".zip"):
        return (
            "windows",
            "Portable Windows Manager — Extract anywhere & run `Yasbrutalist Manager.exe`",
            1,
        )
    if low.endswith(".zip"):
        return (
            "windows",
            "Manual Shell Bundle — Extract outside `yasbc -c` & run `.\\Update-Shell.ps1 -Reload`",
            2,
        )
    if low.endswith(".whl"):
        return ("python", "Python Wheel — Direct install with `pipx` / `uv tool`", 0)
    if low.endswith(".tar.gz"):
        return ("python", "Source Archive (sdist) — Standard Python source package", 1)
    return ("other", "Release asset", 9)


def _collect_assets(assets_dir, tag):
    """Collect built release assets with sizes & SHA-256 checksums, or fallback placeholders."""
    if assets_dir is not None and Path(assets_dir).is_dir():
        found = []
        for path in sorted(Path(assets_dir).iterdir(), key=lambda p: p.name.lower()):
            if not path.is_file():
                continue
            low = path.name.lower()
            if not (
                low.endswith("-setup.exe")
                or low.endswith(".zip")
                or low.endswith(".whl")
                or low.endswith(".tar.gz")
            ):
                continue
            group, desc, order = _describe_asset(path.name)
            found.append(
                {
                    "name": path.name,
                    "group": group,
                    "desc": desc,
                    "order": order,
                    "size": _human_size(path.stat().st_size),
                    "sha256": _sha256(path),
                }
            )
        if found:
            return found
    # Fallback entries when generating notes without local build artifacts
    return [
        {
            "name": f"yasbrutalist-{tag}-setup.exe",
            "group": "windows",
            "order": 0,
            "desc": "Windows Installer (Recommended) — Installs Yasbrutalist Manager GUI & CLI",
            "size": "—",
            "sha256": "",
        },
        {
            "name": f"yasbrutalist-{tag}-portable.zip",
            "group": "windows",
            "order": 1,
            "desc": "Portable Windows Manager — Extract anywhere & run `Yasbrutalist Manager.exe`",
            "size": "—",
            "sha256": "",
        },
        {
            "name": f"yasbrutalist-{tag}.zip",
            "group": "windows",
            "order": 2,
            "desc": "Manual Shell Bundle — Extract outside `yasbc -c` & run `.\\Update-Shell.ps1 -Reload`",
            "size": "—",
            "sha256": "",
        },
        {
            "name": "yasbrutalist.zip",
            "group": "windows",
            "order": 3,
            "desc": "Latest Shell Bundle alias — Same bundle as the versioned ZIP",
            "size": "—",
            "sha256": "",
        },
    ]


def notes(log, tag, repo, assets_dir=None):
    version, _ = parse_version(tag)
    tag = "v" + version
    releases = log["releases"]
    matches = [
        i
        for i, entry in enumerate(releases)
        if entry["version"] == version and entry["tag"] == tag
    ]
    if len(matches) != 1:
        raise ValueError(f"Expected exactly one changelog entry for {tag}")
    index = matches[0]
    entry = releases[index]
    url = f"https://github.com/{repo}"
    source = f"git+{url}.git@{tag}"
    latest_source = f"git+{url}.git@nightly"
    assets_url = f"{url}/releases/download/{quote(tag)}"
    if not entry["highlights"] or not entry["title"].strip():
        raise ValueError(f"Missing highlights or title for {tag}")
    lines = [f"## {entry['title']}", ""]
    for group in entry["highlights"]:
        if (
            not group["items"]
            or not group["category"].strip()
            or any(not s.strip() for s in group["items"])
        ):
            raise ValueError(f"Fill in changelog.json for {tag} before publishing")
        lines += ["### " + group["category"], ""]
        lines.extend("- " + item for item in group["items"])
        lines.append("")
    if index + 1 < len(releases):
        previous = releases[index + 1]["tag"]
        lines += [
            f"**Full Changelog**: [{previous}...{tag}]({url}/compare/{previous}...{tag})",
            "",
        ]
    else:
        lines += [
            "[Original Neobrutal configuration](https://github.com/amnweb/yasb-addons/tree/main/configs/amnweb/neobrutal/1)",
            "",
        ]

    # Terminal installation instructions BEFORE the download tables
    lines += [
        f"## Install Yasbrutalist {tag}",
        "",
        "Install [YASB 3](https://github.com/amnweb/yasb/releases) on Windows 11 first.",
        "",
        "### Recommended — Install & Update with `yasbc addons`",
        "",
        "For an existing installation, use **Shell Settings → Updates** to preserve your layout. "
        "When switching to yasbc, use **Shell Settings → Backups → Migrate to yasbc** if available.",
        "",
        "Direct addon commands replace the config folder. YASB saves a ZIP under `~/.config/yasb-backups`. "
        "If you see the starter layout, use **Backups → Settings only** on your previous snapshot.",
        "",
        "```powershell",
        "# Install directly from GitHub via yasbc addons (recommended)",
        f"yasbc addons install {url}",
        "",
        "# Update an existing Yasbrutalist addon install",
        "yasbc addons update dadangdut33.yasbrutalist",
        "```",
        "",
        "### Alternative — Terminal CLI (`uvx` / `pipx`)",
        "",
        "If `yasbc` is not on PATH or you prefer the Yasbrutalist CLI/Manager, it backs up under `~/.config/yasb-backups` and preserves your `config.yaml` when updating.",
        "",
        "```powershell",
        "# First install with uvx",
        f'uvx --from "{source}" yasbrutalist install --reload',
        "",
        "# Update an existing install (preserves config.yaml)",
        f'uvx --from "{source}" yasbrutalist update --reload',
        "",
        "# Or keep the CLI installed with pipx",
        f'pipx install "{source}"',
        "yasbrutalist install --reload",
        "```",
        "",
        "### Latest Commit (Nightly / Development — uvx / pipx)",
        "",
        "Install or update directly from the latest commit on `nightly` (tracks development builds instead of tagged releases):",
        "",
        "```powershell",
        f'uvx --from "{latest_source}" yasbrutalist install --reload',
        f'uvx --from "{latest_source}" yasbrutalist update --reload',
        "```",
        "",
        f"## Downloads — {tag}",
        "",
        f"> Built automatically via [GitHub Actions]({url}/blob/master/.github/workflows/release.yml). Verify downloads with [SHA256SUMS.txt]({assets_url}/SHA256SUMS.txt).",
        "",
    ]

    staged = _collect_assets(assets_dir, tag)
    grouped = {}
    for item in staged:
        grouped.setdefault(item["group"], []).append(item)

    group_headings = [
        ("windows", "### Windows Manager & Shell Bundle"),
        ("python", "### Python Package (uvx / pipx / pip)"),
        ("other", "### Additional Downloads"),
    ]
    for group_key, heading in group_headings:
        items = grouped.get(group_key)
        if not items:
            continue
        lines += [
            heading,
            "",
            "| File | Description | Size | SHA256 |",
            "|------|-------------|------|--------|",
        ]
        for item in sorted(items, key=lambda x: (x["order"], x["name"].lower())):
            fname = item["name"]
            dl_url = f"{assets_url}/{quote(fname)}"
            sha_cell = (
                f"`{item['sha256']}`"
                if item["sha256"]
                else f"[SHA256SUMS.txt]({assets_url}/SHA256SUMS.txt)"
            )
            lines.append(
                f"| [{fname}]({dl_url}) | {item['desc']} | {item['size']} | {sha_cell} |"
            )
        lines.append("")

    lines += [
        "Both Windows Manager builds include `yasbrutalist.exe` for the command line. Use **Updates** in Shell Settings or the Manager to check for newer releases.",
        "",
        f"[Installation guide and pipx commands]({url}/blob/{tag}/README.md#install)",
        "",
    ]
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest="action", required=True)
    version = actions.add_parser("version", help="Show or change the release version")
    version.add_argument(
        "target", nargs="?", help="major, minor, patch, or an explicit version"
    )
    version.add_argument("--dry-run", action="store_true")
    version.add_argument(
        "--change",
        action="append",
        help="Supply a changelog bullet instead of Git subjects. Repeat as needed.",
    )
    generate = actions.add_parser(
        "notes", help="Generate release notes from changelog.json"
    )
    generate.add_argument("--tag")
    generate.add_argument("--repo", default=os.getenv("GITHUB_REPOSITORY") or REPO)
    generate.add_argument(
        "--assets-dir",
        type=Path,
        default=None,
        help="Directory containing built release assets to include with sizes and SHA-256 checksums",
    )
    generate.add_argument("--output", type=Path, default=ROOT / "dist/RELEASE_NOTES.md")
    args = parser.parse_args()
    try:
        if args.action == "version":
            set_version(ROOT, args.target, args.dry_run, args.change)
        else:
            log = json.loads((ROOT / "changelog.json").read_text(encoding="utf-8"))
            body = notes(
                log, args.tag or log["current"], args.repo, assets_dir=args.assets_dir
            )
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(body, encoding="utf-8")
            print(f"Wrote {args.output}")
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
