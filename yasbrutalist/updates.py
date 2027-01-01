"""Download release assets only from the project's stable GitHub releases."""
from __future__ import annotations

import hashlib
import re
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path, PureWindowsPath
from zipfile import BadZipFile, ZipFile

from . import REPO, SHELL_ID, cli


def stable(timeout: float = 12) -> str:
    release = cli.fetch_latest_release(timeout=timeout)
    if not release["ok"]:
        if release["status"] == 404:
            raise RuntimeError("No public stable release is available yet.")
        raise RuntimeError(f"GitHub check failed. {release['error']}")
    return validate_tag(release["tag"])


def validate_tag(tag: str) -> str:
    if not re.fullmatch(r"v\d+\.\d+\.\d+", tag):
        raise ValueError("Expected a stable release tag such as v0.1.0.")
    return tag


def download(tag: str, name: str, directory: Path, timeout: float = 30) -> Path:
    validate_tag(tag)
    if name not in ("yasbrutalist.zip", f"yasbrutalist-{tag}-setup.exe", f"yasbrutalist-{tag}-portable.zip"):
        raise ValueError("Unknown release file.")
    base = f"https://github.com/{REPO}/releases/download/{tag}/"
    with urllib.request.urlopen(base + "SHA256SUMS.txt", timeout=timeout) as response:
        sums = response.read(65536).decode("utf-8-sig")
    hashes = re.findall(r"^([0-9a-fA-F]{64})[ \t]+\*?" + re.escape(name) + r"\r?$", sums, re.M)
    if len(hashes) != 1:
        raise ValueError(f"No unique SHA-256 checksum found for {name}.")
    target = directory / name
    digest = hashlib.sha256()
    with urllib.request.urlopen(base + name, timeout=timeout) as response, target.open("xb") as out:
        while chunk := response.read(1024 * 1024):
            if out.tell() + len(chunk) > 300 * 1024 * 1024:
                raise ValueError("Download exceeds the allowed size.")
            digest.update(chunk)
            out.write(chunk)
    if digest.hexdigest() != hashes[0].lower():
        raise ValueError(f"Checksum mismatch for {name}. Update cancelled.")
    return target


def unpack(archive: Path, destination: Path) -> None:
    try:
        with ZipFile(archive) as bundle:
            total = 0
            for entry in bundle.infolist():
                path = PureWindowsPath(entry.filename)
                total += entry.file_size
                if (path.anchor or ".." in path.parts or ":" in entry.filename
                        or any(part.endswith((" ", ".")) for part in path.parts)
                        or total > 900 * 1024 * 1024):
                    raise ValueError("Invalid path or size in release ZIP.")
            bundle.extractall(destination)
    except BadZipFile as exc:
        raise ValueError("Invalid release ZIP.") from exc


def apply_latest(args, target: Path, info: dict) -> int:
    original_explicit = getattr(args, "target", None)
    args.target = str(target)
    tag = stable(args.timeout)
    if getattr(args, "expected_tag", None) and tag != args.expected_tag:
        raise ValueError("The release has changed. Check again before installing.")
    if info["kind"] == "yasbrutalist":
        comparison = cli.compare_versions(tag, info["version"])
        if comparison is None:
            raise ValueError("Installed version is unknown or a prerelease. Review the bundled version and use apply.")
        if comparison <= 0:
            print(f"No newer stable shell available. Installed v{info['version']}, latest {tag}.")
            return 0
    # Prioritize YASB 3's native `yasbc addons` when updating the live default config (not dry-run/custom target).
    if not getattr(args, "dry_run", False) and cli.is_live_yasb_target(target, original_explicit):
        ok, msg = cli.try_yasbc_addons(
            "update" if info["kind"] == "yasbrutalist" else "install",
            target,
            preserve_config=(info["kind"] == "yasbrutalist"),
            repo=getattr(args, "repo", REPO),
        )
        if ok:
            print(msg)
            if getattr(args, "reload", False):
                rok, rmsg = cli.reload_yasb()
                print(rmsg)
                if not rok:
                    return 1
            return 0
    with tempfile.TemporaryDirectory(prefix="yasbrutalist-") as temp:
        root = Path(temp)
        archive = download(tag, "yasbrutalist.zip", root, args.timeout)
        src = root / "shell"
        unpack(archive, src)
        manifest = cli.read_manifest(src)
        if (manifest.get("id") != SHELL_ID or manifest.get("shellVersion") != tag[1:]
                or not all((src / name).is_file() for name in
                           ("config.yaml", "widgets/BrutShell/Shell.qml", "layouts/neobrutal.qml", "themes/neobrutal.qml"))):
            raise ValueError("Release contents do not match the requested shell and version.")
        return cli.cmd_install(args, source=src)


def distribution() -> str:
    if not getattr(sys, "frozen", False):
        return "python"
    return "setup" if Path(sys.executable).with_name("installed.flag").exists() else "portable"


def prepare_manager(tag: str, folder: Path | None = None) -> Path:
    """Stage an installer or a complete adjacent portable copy without overwriting running files."""
    validate_tag(tag)
    if cli.compare_versions(tag, cli.bundled_version()) != 1:
        raise ValueError("This manager is already current or uses a prerelease build.")
    mode = distribution()
    if mode == "setup":
        cache = cli.default_backup_root().parent / "updates"
        cache.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=cache) as temp:
            installer = download(tag, f"yasbrutalist-{tag}-setup.exe", Path(temp))
            return installer.replace(cache / installer.name)
    parent = folder or Path(sys.executable).parent.parent
    final = parent / f"Yasbrutalist-{tag}"
    if final.exists():
        raise ValueError(f"{final} already exists. Choose another destination.")
    with tempfile.TemporaryDirectory(dir=parent) as temp:
        root = Path(temp)
        archive = download(tag, f"yasbrutalist-{tag}-portable.zip", root)
        unpack(archive, root / "stage")
        if not all((root / "stage" / name).is_file() for name in ("Yasbrutalist Manager.exe", "yasbrutalist.exe", "_internal/yasbrutalist/shell/manifest.json")):
            raise ValueError("The portable manager is missing from the ZIP.")
        (root / "stage").rename(final)
    return final / "Yasbrutalist Manager.exe"


def upgrade(args) -> int:
    tag = stable()
    if cli.compare_versions(tag, cli.bundled_version()) != 1:
        print(f"No newer stable manager available. Latest release is {tag}.")
        return 0
    setup = distribution() == "setup"
    folder = Path(args.destination or Path.cwd()).resolve()
    question = f"Launch the {tag} installer?" if setup else f"Extract the portable {tag} manager under {folder}?"
    if not args.yes and not cli.confirm_prompt(question):
        print("Cancelled. Use --yes to confirm.")
        return 2
    if not setup:
        folder.mkdir(parents=True, exist_ok=True)
    path = prepare_manager(tag, folder)
    if setup:
        subprocess.Popen([str(path)], cwd=path.parent)
        print("Installer launched.")
    else:
        print(f"Portable Windows manager ready at {path}")
    return 0
