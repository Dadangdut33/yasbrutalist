"""Manage the native YASB addon without leaving a hidden terminal prompt."""
from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

from . import REPO, SHELL_ID, cli

SOURCE = f"https://github.com/{REPO}"
RUN = dict(creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), capture_output=True,
           text=True, encoding="utf-8", errors="replace", check=False)


def _active_config(exe: str, target: Path) -> bool:
    # Never rely on the default folder guess for a command that replaces the whole config.
    try:
        result = subprocess.run([exe, "-c"], stdin=subprocess.DEVNULL, timeout=5, **RUN)
        path = Path(result.stdout.strip())
        return result.returncode == 0 and path.is_absolute() and path.resolve() == target.resolve()
    except (OSError, subprocess.SubprocessError):
        return False


def _restore(target: Path, backup: Path, paths: list[Path]) -> None:
    for rel in paths:
        src = backup / "files" / rel
        dst = target / rel
        if not dst.resolve().is_relative_to(target.resolve()):
            raise ValueError(f"Unsafe restore path {rel}")
        if dst.is_file() and cli.sha256_file(src) == cli.sha256_file(dst):
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        if cli.sha256_file(dst) != cli.sha256_file(src):
            raise OSError(f"Could not restore {rel}")


def try_native(target: Path, info: dict, backup_root: Path, *, expected_tag: str | None = None,
               allow_install: bool = False) -> bool:
    """Return False only before starting yasbc, when a file-based install is appropriate."""
    before = info["manifest"]
    update = info["kind"] == "yasbrutalist"
    if update:
        if not before.get("source"):
            return False  # A manual install has no registered addon to update.
        if before.get("id") != SHELL_ID or str(before["source"]).rstrip("/").lower() != SOURCE.lower():
            raise ValueError("The installed addon source does not match the official repository.")
        if not isinstance(before.get("version"), int):
            raise ValueError("The installed addon has no valid version counter.")
    elif not allow_install:
        return False
    exe = cli.yasbc_path()
    if not exe or not _active_config(exe, target):
        return False
    if target.parent == target or target == Path.home().resolve():
        raise ValueError("Choose a dedicated YASB configuration folder.")
    paths = cli.collect_target_files(target)
    backup = cli.make_backup(target, backup_root, "manual", paths, info)
    if backup:
        print(f"Backup saved to {backup}")
    command = ["update", SHELL_ID] if update else ["install", SOURCE, "--force"]
    if cli.read_manifest(target) != before:
        raise ValueError("The installed shell changed. Check again before installing.")
    # One answer to the confirmed operation, then EOF. Never retry with a forced install.
    try:
        proc = subprocess.run([exe, "addons", *command], input="y\n", timeout=120, **RUN)
        if proc.returncode:
            detail = (proc.stderr or proc.stdout or "").strip()[-480:]
            raise RuntimeError(f"yasbc exited with code {proc.returncode}. {detail}")
        after = cli.read_manifest(target)
        if (after.get("id") != SHELL_ID or str(after.get("source", "")).rstrip("/").lower() != SOURCE.lower()
                or not isinstance(after.get("shellVersion"), str) or not isinstance(after.get("version"), int)
                or not (target / "shell/BrutShell/Shell.qml").is_file()):
            raise ValueError("Could not verify the installed addon.")
        if expected_tag and "v" + after["shellVersion"] != expected_tag:
            raise ValueError(f"yasbc did not install {expected_tag}.")
        already_current = (
            update and not expected_tag
            and after["version"] == before["version"]
            and after["shellVersion"] == before.get("shellVersion")
        )
        if update and not already_current and after["version"] <= before["version"]:
            raise ValueError("yasbc did not install a newer addon.")
        if update and backup:
            _restore(target, backup, [p for p in paths if p.as_posix() in ("config.yaml", "config.yaml.bak")])
    except (OSError, ValueError, subprocess.SubprocessError, RuntimeError) as exc:
        if backup:
            _restore(target, backup, paths)
        raise RuntimeError(f"Addon installation failed. {exc}") from exc
    if already_current:
        print(f"Already up to date (Yasbrutalist v{after['shellVersion']}).")
    else:
        print(f"Installed Yasbrutalist v{after['shellVersion']} via yasbc.")
    return True
