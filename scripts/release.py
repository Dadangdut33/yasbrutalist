"""Prepare a version or render the same release notes used by GitHub Actions."""
import argparse
from datetime import date
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
VERSION = re.compile(r"v?((?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*))(?:-(alpha|beta|rc)\.?(\d+))?")
REPO = "Dadangdut33/yasbrutalist"


def parse_version(value):
    match = VERSION.fullmatch(value)
    if not match:
        raise ValueError("Expected X.Y.Z or vX.Y.Z, optionally followed by -alpha.N, -beta.N or -rc.N")
    base, stage, number = match.groups()
    python_version = base
    if stage:
        python_version += {"alpha": "a", "beta": "b", "rc": "rc"}[stage] + str(int(number))
    return value.removeprefix("v"), python_version


def next_version(current, target):
    if target in ("major", "minor", "patch"):
        parts = list(map(int, current.split("-")[0].split(".")))
        i = ("major", "minor", "patch").index(target)
        parts[i] += 1
        target = ".".join(map(str, parts[:i + 1] + [0] * (2 - i)))
    return parse_version(target)


def changes_since(root, tag):
    # Only collect changes since a real tag. Never use the full development history.
    if not (root / ".git").exists():
        return []
    ref = f"refs/tags/{tag}"
    if subprocess.run(["git", "show-ref", "--quiet", "--verify", ref], cwd=root).returncode:
        return []
    output = subprocess.check_output(
        ["git", "log", "--no-merges", "--reverse", "--format=%s", f"{ref}..HEAD"],
        cwd=root, encoding="utf-8",
    )
    return list(dict.fromkeys(line for line in output.splitlines() if line.strip()))


def set_version(root, target, dry_run=False, changes=None):
    files = ("manifest.json", "changelog.json", "pyproject.toml", "yasbrutalist/__init__.py")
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
    manifest.update(shellVersion=version, released=today)
    log["current"] = version
    log["releases"].insert(0, {
        "version": version, "tag": "v" + version, "date": today,
        "title": f"What’s new in v{version}",
        "highlights": [{"category": f"Changes since v{current}", "items": items}],
    })
    updated = {
        "manifest.json": json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        "changelog.json": json.dumps(log, ensure_ascii=False, indent=2) + "\n",
    }
    for name, key in (("pyproject.toml", "version"), ("yasbrutalist/__init__.py", "__version__")):
        text = original[name].decode().replace("\r\n", "\n")
        updated[name], count = re.subn(rf'(?m)^{key}\s*=\s*"[^"]+"$', f'{key} = "{package}"', text)
        if count != 1:
            raise ValueError(f"Expected exactly one {key} field in {name}")

    print(f"{'Preview' if dry_run else 'Setting'} v{current} -> v{version} (Python {package})")
    print("Files:", ", ".join(files))
    print(f"Review {len(items)} changelog item(s)." if items else "Fill in the empty changelog entry before publishing.")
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


def notes(log, tag, repo):
    version, _ = parse_version(tag)
    tag = "v" + version
    releases = log["releases"]
    matches = [i for i, entry in enumerate(releases) if entry["version"] == version and entry["tag"] == tag]
    if len(matches) != 1:
        raise ValueError(f"Expected exactly one changelog entry for {tag}")
    index = matches[0]
    entry = releases[index]
    url = f"https://github.com/{repo}"
    source = f"git+{url}.git@{tag}"
    assets = f"{url}/releases/download/{tag}"
    if not entry["highlights"] or not entry["title"].strip():
        raise ValueError(f"Missing highlights or title for {tag}")
    lines = [f"## {entry['title']}", ""]
    for group in entry["highlights"]:
        if not group["items"] or not group["category"].strip() or any(not s.strip() for s in group["items"]):
            raise ValueError(f"Fill in changelog.json for {tag} before publishing")
        lines += ["### " + group["category"], ""]
        lines.extend("- " + item for item in group["items"])
        lines.append("")
    if index + 1 < len(releases):
        previous = releases[index + 1]["tag"]
        lines += [f"[Full changelog from {previous} to {tag}]({url}/compare/{previous}...{tag})", ""]
    else:
        lines += ["[Original Neobrutal configuration](https://github.com/amnweb/yasb-addons/tree/main/configs/amnweb/neobrutal/1)", ""]
    lines += [rf"""## Install Yasbrutalist {tag}

Install [YASB 3](https://github.com/amnweb/yasb/releases) on Windows 11 first.

**Windows Manager** — Download the [setup EXE]({assets}/yasbrutalist-{tag}-setup.exe) or extract the [portable ZIP]({assets}/yasbrutalist-{tag}-portable.zip) to a separate folder. Open `Yasbrutalist Manager.exe` and choose **Install shell**. If you already have a shell, review the changes before applying or replacing it. Choose **Start** or **Reload** to activate it.

Both Windows builds include `yasbrutalist.exe` for the command line. Use **Updates** in the manager to check for newer versions of the shell and manager separately. [SHA-256 checksums]({assets}/SHA256SUMS.txt) cover both downloads.

**First install with Git and uv** — The installer asks before replacing another shell and backs it up under `%LOCALAPPDATA%\Yasbrutalist\backups`.

```powershell
uvx --from "{source}" yasbrutalist install --reload
```

**First install with pipx** — Use this option to keep the CLI installed.

```powershell
pipx install "{source}"
yasbrutalist install --reload
```

**Update an existing install** — This preserves `config.yaml` and works even if your development build has a higher version number.

```powershell
uvx --from "{source}" yasbrutalist update --reload
```

**Manual ZIP** — Download [yasbrutalist.zip]({assets}/yasbrutalist.zip) and verify it against [SHA256SUMS.txt]({assets}/SHA256SUMS.txt). Extract outside the folder shown by `yasbc -c`. For a first install, back up that folder and copy the extracted files into the empty folder. To update, run `.\Update-Shell.ps1 -Reload` from the extracted folder.

[Installation guide and pipx commands]({url}/blob/{tag}/README.md#install)
"""]
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest="action", required=True)
    version = actions.add_parser("version", help="Show or change the release version")
    version.add_argument("target", nargs="?", help="major, minor, patch, or an explicit version")
    version.add_argument("--dry-run", action="store_true")
    version.add_argument("--change", action="append", help="Supply a changelog bullet instead of Git subjects. Repeat as needed.")
    generate = actions.add_parser("notes", help="Generate release notes from changelog.json")
    generate.add_argument("--tag")
    generate.add_argument("--repo", default=os.getenv("GITHUB_REPOSITORY") or REPO)
    generate.add_argument("--output", type=Path, default=ROOT / "dist/RELEASE_NOTES.md")
    args = parser.parse_args()
    try:
        if args.action == "version":
            set_version(ROOT, args.target, args.dry_run, args.change)
        else:
            log = json.loads((ROOT / "changelog.json").read_text(encoding="utf-8"))
            body = notes(log, args.tag or log["current"], args.repo)
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(body, encoding="utf-8")
            print(f"Wrote {args.output}")
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
