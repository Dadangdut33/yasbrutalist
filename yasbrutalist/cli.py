"""CLI for installing, replacing, updating, checking, and restoring Yasbrutalist for YASB 3."""

from __future__ import annotations

import argparse
from contextlib import nullcontext
import datetime as dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

from . import CONFIG_PREFIX, REPO, SHELL_ID, __version__

SHELL_COMPONENTS = ("shell", "widgets", "layouts", "themes", "manifest.json", "changelog.json", ".github/FUNDING.yml")
OLD_SHELL_REMOVABLE = ("shell", "widgets", "layouts", "themes", "manifest.json", "changelog.json", "config.yaml", "styles.css")
LEGACY_WIDGET_SHELL_DIRS = ("BrutShell", "BrutKit", "BrutSkin", "BrutMenu")
BRUTSHELL_ROOT_FILES = {
    "qmldir", "Shell.qml", "ShellData.qml", "Model.js",
    "ProcessData.js", "Release.js", "Activity.js", "NetworkLog.js",
}
BACKUP_SKIP_NAMES = {"yasb.log", "__pycache__", ".git", ".DS_Store", "Thumbs.db"}
BACKUP_SKIP_SUFFIXES = (".log", ".lock", ".tmp")
SEMVER_RE = re.compile(r"^v?(0|[1-9]\d*)\.(0|[1-9]\d*)(?:\.(0|[1-9]\d*))?$")


def shell_source_dir() -> Path:
    """Locate bundled shell files inside the installed wheel or a local repo checkout."""
    pkg_dir = Path(__file__).resolve().parent
    bundled = pkg_dir / "shell"
    if (bundled / "manifest.json").is_file() and (bundled / "widgets").is_dir():
        return bundled
    repo_root = pkg_dir.parent
    if (repo_root / "manifest.json").is_file() and (repo_root / "widgets").is_dir():
        return repo_root
    raise RuntimeError("Could not locate Yasbrutalist shell files in the package or checkout.")


def read_manifest(directory: Path) -> dict[str, Any]:
    path = directory / "manifest.json"
    if not path.is_file():
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        return data if isinstance(data, dict) else {}
    except (OSError, json.JSONDecodeError):
        return {}


def bundled_version(source: Path | None = None) -> str:
    src = source or shell_source_dir()
    return str(read_manifest(src).get("shellVersion") or __version__)


def compare_versions(tag: str, current: str) -> int | None:
    """Compare stable semver tags (matches shell/BrutShell/Release.js). Ignore prereleases."""
    remote = SEMVER_RE.match((tag or "").strip())
    local = SEMVER_RE.match((current or "").strip())
    if not remote or not local:
        return None
    for idx in range(1, 4):
        diff = int(remote.group(idx) or 0) - int(local.group(idx) or 0)
        if diff != 0:
            return 1 if diff > 0 else -1
    return 0


def detect_yasb_config(explicit: str | None = None) -> Path:
    """Return the active YASB config directory via --target, `yasbc -c`, or default path."""
    if explicit:
        return Path(explicit).expanduser().resolve()
    try:
        proc = subprocess.run(
            ["yasbc", "-c"],
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        if proc.returncode == 0:
            lines = [line.strip() for line in proc.stdout.splitlines() if line.strip()]
            if lines and Path(lines[-1]).is_absolute():
                return Path(lines[-1]).expanduser().resolve()
    except (OSError, subprocess.SubprocessError):
        pass
    return (Path.home() / ".config" / "yasb").resolve()


def default_state_root() -> Path:
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        return (Path(local_app_data) / "Yasbrutalist").resolve()
    return (Path.home() / ".local" / "share" / "yasbrutalist").resolve()


def default_backup_root(explicit: str | None = None) -> Path:
    if explicit:
        return Path(explicit).expanduser().resolve()
    return (Path.home() / ".config" / "yasb-backups").resolve()


def ensure_disjoint(source: Path, target: Path) -> None:
    src = source.resolve()
    dst = target.resolve()
    if src == dst or src in dst.parents or dst in src.parents:
        raise ValueError(f"Source ({src}) and target ({dst}) directories must be separate.")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def inspect_target(target: Path) -> dict[str, Any]:
    """Classify the shell currently installed in target."""
    config_file = target / "config.yaml"
    manifest = read_manifest(target)
    has_config = config_file.is_file()
    has_assets = any((target / name).exists() for name in ("shell", "widgets", "layouts", "themes", "styles.css", "manifest.json"))

    if not target.exists() or (not has_config and not has_assets):
        return {"kind": "empty", "manifest": {}, "version": None, "title": None}

    is_yasbrutalist = False
    if has_config:
        try:
            first_line = config_file.read_text(encoding="utf-8", errors="replace").splitlines()[:1]
            if first_line and first_line[0].lstrip("\ufeff").startswith(CONFIG_PREFIX):
                is_yasbrutalist = True
        except OSError:
            pass
    if manifest.get("id") == SHELL_ID:
        is_yasbrutalist = True

    if is_yasbrutalist:
        return {
            "kind": "yasbrutalist",
            "manifest": manifest,
            "version": str(manifest.get("shellVersion") or "unknown"),
            "title": str(manifest.get("title") or "Yasbrutalist"),
        }
    return {
        "kind": "other",
        "manifest": manifest,
        "version": str(manifest.get("shellVersion") or manifest.get("version") or "unknown") if manifest else None,
        "title": str(manifest.get("title") or manifest.get("id") or "Existing YASB config"),
    }


def collect_source_files(source: Path, include_config: bool) -> list[tuple[Path, Path]]:
    """Return list of (absolute_source_path, relative_path) to deploy."""
    entries: list[tuple[Path, Path]] = []
    for component in SHELL_COMPONENTS:
        item = source / component
        if item.is_file():
            entries.append((item, Path(component)))
        elif item.is_dir():
            for child in sorted(item.rglob("*")):
                if child.is_file():
                    entries.append((child, child.relative_to(source)))
    if include_config:
        cfg = source / "config.yaml"
        if cfg.is_file():
            entries.append((cfg, Path("config.yaml")))
    return entries


def _files_identical(src: Path, dst: Path) -> bool:
    try:
        if src.stat().st_size != dst.stat().st_size:
            return False
        with src.open("rb") as a, dst.open("rb") as b:
            while True:
                ca = a.read(65536)
                cb = b.read(65536)
                if ca != cb:
                    return False
                if not ca:
                    return True
    except OSError:
        return False


def compute_changes(source: Path, target: Path, include_config: bool) -> list[dict[str, Any]]:
    changes: list[dict[str, Any]] = []
    target_resolved = target.resolve()
    for src_file, rel in collect_source_files(source, include_config=include_config):
        dst_file = target / rel
        if rel.is_absolute() or ".." in rel.parts or dst_file.is_symlink():
            if not dst_file.resolve().is_relative_to(target_resolved):
                raise ValueError(f"File outside the selected configuration: {rel}")
        exists = dst_file.is_file()
        if not exists or not _files_identical(src_file, dst_file):
            changes.append({
                "from": src_file,
                "to": dst_file,
                "relative": rel,
                "exists": exists,
                "hash": sha256_file(src_file),
            })
    return changes


def should_skip_backup_path(rel: Path) -> bool:
    for part in rel.parts:
        if part in BACKUP_SKIP_NAMES:
            return True
    return rel.name.endswith(BACKUP_SKIP_SUFFIXES)


def collect_target_files(target: Path) -> list[Path]:
    """Collect all backup-worthy files inside a YASB config directory."""
    if not target.exists():
        return []
    found: list[Path] = []
    for child in sorted(target.rglob("*")):
        if not child.is_file():
            continue
        rel = child.relative_to(target)
        if should_skip_backup_path(rel):
            continue
        found.append(rel)
    return found


def make_backup(
    target: Path,
    backup_root: Path,
    kind: str,
    rel_paths: list[Path],
    previous_info: dict[str, Any] | None = None,
) -> Path | None:
    """Copy `rel_paths` from `target` into a timestamped folder with backup-meta.json."""
    ensure_disjoint(target, backup_root)
    existing = [rel for rel in rel_paths if (target / rel).is_file()]
    if not existing:
        return None
    if any(not (target / rel).resolve().is_relative_to(target.resolve()) for rel in existing):
        raise ValueError("Backup includes a file outside the selected configuration.")
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S-%f")[:19]
    folder = backup_root / f"{stamp}-{kind}"
    suffix = 1
    while folder.exists():
        folder = backup_root / f"{stamp}-{kind}-{suffix}"
        suffix += 1
    files_root = folder / "files"
    files_root.mkdir(parents=True, exist_ok=True)
    for rel in existing:
        dst = files_root / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(target / rel, dst)
    meta = {
        "kind": kind,
        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
        "target": str(target),
        "previousShell": (previous_info or {}).get("title") or (previous_info or {}).get("kind") or "unknown",
        "previousKind": (previous_info or {}).get("kind") or "unknown",
        "previousVersion": (previous_info or {}).get("version"),
        "fileCount": len(existing),
        "files": [rel.as_posix() for rel in existing],
        "hashes": {rel.as_posix(): sha256_file(files_root / rel) for rel in existing},
    }
    (folder / "backup-meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    return folder


def clear_shell_artifacts(target: Path) -> None:
    """Remove old shell directories and config files after a full backup before replacement."""
    for name in OLD_SHELL_REMOVABLE:
        item = target / name
        if item.is_dir():
            shutil.rmtree(item)
        elif item.is_file() or item.is_symlink():
            item.unlink()


def write_install_meta(target: Path, version: str) -> None:
    exe = (sys.executable or "").replace("\\", "/").lower()
    pkg = Path(__file__).resolve().as_posix().lower()
    if getattr(sys, "frozen", False):
        src = "Windows Manager"
    elif "pipx" in exe or "pipx" in pkg:
        src = "pipx CLI"
    elif "/uv/cache/" in exe or "/uv/cache/" in pkg or "archive-v0" in exe:
        src = "uvx CLI"
    elif "site-packages" in pkg:
        src = "Python package (CLI)"
    else:
        src = "Local checkout (CLI)"
    meta = {
        "source": src,
        "version": version,
        "installedAt": dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "repo": REPO,
    }
    (target / ".yasbrutalist-install.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")


def _copy_priority(relative: Path | str) -> tuple[int, str]:
    rel = str(relative).replace("\\", "/").lower()
    if rel.startswith("shell/brutskin/"):
        return (0, rel)
    if rel.startswith("shell/brutkit/"):
        return (1, rel)
    if rel.startswith("shell/brutshell/") or rel.startswith("shell/brutmenu/"):
        return (2, rel)
    if rel.startswith("themes/"):
        return (3, rel)
    if rel.startswith("widgets/"):
        return (4, rel)
    if rel.startswith("layouts/"):
        return (5, rel)
    return (6, rel)


def copy_changes(changes: list[dict[str, Any]]) -> None:
    for change in sorted(changes, key=lambda c: _copy_priority(c["relative"])):
        dst: Path = change["to"]
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(change["from"], dst)
        if sha256_file(dst) != change["hash"]:
            raise IOError(f"Integrity verification failed after copying {change['relative']}")


def yasbc_path() -> str | None:
    found = shutil.which("yasbc.exe") or shutil.which("yasbc")
    if found:
        return found
    default_exe = Path(r"C:\Program Files\YASB\yasbc.exe")
    return str(default_exe) if default_exe.is_file() else None


def try_yasbc_addons(
    mode: str,
    target: Path,
    *,
    preserve_config: bool = True,
    repo: str = REPO,
    addon_id: str = SHELL_ID,
    timeout: float = 90.0,
) -> tuple[bool, str]:
    """Prioritize YASB 3's native `yasbc addons` for install/update when targeting active YASB config.

    Returns (handled_ok, message). Falls back cleanly if yasbc is missing or fails.
    """
    exe = yasbc_path()
    if not exe:
        return False, "yasbc not found on PATH"
    cfg_file = target / "config.yaml"
    saved_cfg: bytes | None = None
    if preserve_config and cfg_file.is_file():
        try:
            saved_cfg = cfg_file.read_bytes()
        except OSError:
            saved_cfg = None
    url = f"https://github.com/{repo}"
    cmd = [exe, "addons", "update", addon_id] if mode == "update" else [exe, "addons", "install", url, "--force"]
    try:
        proc = subprocess.run(
            cmd,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            check=False,
        )
        out = (proc.stdout or proc.stderr or "").strip()
        if proc.returncode != 0 and mode == "update":
            # Addon might not yet be registered in yasb-addons index; install from repo directly.
            proc = subprocess.run(
                [exe, "addons", "install", url, "--force"],
                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout,
                check=False,
            )
            out = (proc.stdout or proc.stderr or "").strip()
        if proc.returncode == 0:
            if saved_cfg is not None:
                try:
                    if not cfg_file.is_file() or cfg_file.read_bytes() != saved_cfg:
                        cfg_file.write_bytes(saved_cfg)
                except OSError:
                    pass
            return True, out or f"Completed via yasbc addons ({mode})."
        return False, out or f"yasbc addons exited with code {proc.returncode}"
    except (OSError, subprocess.SubprocessError) as exc:
        return False, str(exc)


def reload_yasb() -> tuple[bool, str]:
    """Ask a running YASB instance to reload via `yasbc reload`."""
    try:
        proc = subprocess.run(["yasbc", "reload"], creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), capture_output=True, text=True, timeout=15, check=False)
        if proc.returncode == 0:
            return True, "Reloaded YASB."
        err = (proc.stderr or proc.stdout).strip() or f"yasbc reload exited with code {proc.returncode}"
        return False, err
    except FileNotFoundError:
        return False, "yasbc not found on PATH; reload YASB manually."
    except subprocess.SubprocessError as exc:
        return False, f"yasbc reload failed: {exc}"


def fetch_latest_release(repo: str = REPO, timeout: float = 10.0) -> dict[str, Any]:
    url = f"https://api.github.com/repos/{repo}/releases/latest"
    req = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": f"yasbrutalist-cli/{__version__}",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            return {
                "ok": True,
                "status": resp.status,
                "tag": data.get("tag_name", ""),
                "url": data.get("html_url", f"https://github.com/{repo}/releases"),
            }
    except urllib.error.HTTPError as exc:
        return {"ok": False, "status": exc.code, "error": f"HTTP {exc.code}"}
    except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as exc:
        return {"ok": False, "status": 0, "error": str(exc)}


def list_backups(backup_root: Path) -> list[dict[str, Any]]:
    if not backup_root.is_dir():
        return []
    items: list[tuple[float, str, dict[str, Any]]] = []
    try:
        entries = list(os.scandir(backup_root))
    except OSError:
        return []
    for dirent in entries:
        try:
            if not dirent.is_dir(follow_symlinks=False):
                continue
            mtime = dirent.stat(follow_symlinks=False).st_mtime
        except OSError:
            continue
        entry = Path(dirent.path)
        meta_file = entry / "backup-meta.json"
        if meta_file.is_file():
            try:
                meta = json.loads(meta_file.read_text(encoding="utf-8-sig"))
                if not isinstance(meta, dict):
                    meta = {}
            except (OSError, json.JSONDecodeError):
                meta = {}
            files_root = entry / "files"
        else:
            # Recognize YASB native `yasbc addons` backups (backup_<id>_YYYY-MM-DD_HHMMSS) and legacy folders
            files_root = entry
            raw_files = [p.relative_to(entry).as_posix() for p in entry.rglob("*") if p.is_file()]
            is_yasb_native = entry.name.startswith("backup_")
            meta = {
                "kind": "yasb-addon" if is_yasb_native else "legacy",
                "timestamp": entry.name,
                "previousShell": "YASB Addon Backup" if is_yasb_native else "Yasbrutalist",
                "fileCount": len(raw_files),
                "files": raw_files,
            }
        items.append((mtime, entry.name, {"name": entry.name, "path": entry, "filesRoot": files_root, "meta": meta}))
    items.sort(key=lambda row: (row[0], row[1]), reverse=True)
    return [row[2] for row in items]


def confirm_prompt(question: str) -> bool:
    if not sys.stdin or not sys.stdin.isatty():
        return False
    try:
        answer = input(f"{question} [y/N]: ").strip().lower()
    except EOFError:
        return False
    return answer in ("y", "yes")


def is_live_yasb_target(target: Path, explicit_target: str | None) -> bool:
    if os.environ.get("QT_QPA_PLATFORM") == "offscreen" and explicit_target:
        return False
    if not explicit_target:
        return True
    try:
        return target.resolve() == detect_yasb_config(None).resolve()
    except OSError:
        return False


def cmd_install(args: argparse.Namespace, source: Path | None = None) -> int:
    explicit_source = source is not None
    source = source or shell_source_dir()
    target = detect_yasb_config(args.target)
    backup_root = default_backup_root(args.backup_dir)
    ensure_disjoint(source, target)
    ensure_disjoint(target, backup_root)
    if target.parent == target or target == Path.home().resolve():
        raise ValueError("Choose a dedicated YASB configuration folder.")
    version = bundled_version(source)
    info = inspect_target(target)

    # Prioritize `yasbc addons` when installing/updating the live default YASB config directly.
    if (
        not explicit_source
        and not args.dry_run
        and not getattr(args, "reset_config", False)
        and is_live_yasb_target(target, args.target)
    ):
        preserve_cfg = info["kind"] == "yasbrutalist"
        addon_mode = "update" if info["kind"] == "yasbrutalist" else "install"
        if info["kind"] != "other" or args.replace or args.yes or confirm_prompt(
            f"Back up old shell in {target} and install Yasbrutalist via yasbc addons?"
        ):
            ok, msg = try_yasbc_addons(addon_mode, target, preserve_config=preserve_cfg)
            if ok:
                print(msg)
                if args.reload:
                    rok, rmsg = reload_yasb()
                    print(rmsg)
                    if not rok:
                        return 1
                return 0

    if info["kind"] == "other":
        existing_files = collect_target_files(target)
        print(f"Detected existing shell in {target}: {info['title']} ({len(existing_files)} files).")
        if args.dry_run:
            print(f"[dry-run] Would back up {len(existing_files)} files to {backup_root} and replace shell with Yasbrutalist v{version}.")
            return 0
        if not args.replace and not args.yes:
            if not confirm_prompt(f"Back up old shell in {target} and replace with Yasbrutalist v{version}?"):
                print("Cancelled. Pass --replace or --yes to replace an existing shell non-interactively.")
                return 2
        backup_dir = make_backup(target, backup_root, "replace", existing_files, info)
        if backup_dir:
            print(f"Backed up old shell to {backup_dir}")
        clear_shell_artifacts(target)
        target.mkdir(parents=True, exist_ok=True)
        changes = compute_changes(source, target, include_config=True)
        copy_changes(changes)
        write_install_meta(target, version)
        print(f"Replaced shell with Yasbrutalist v{version} at {target} ({len(changes)} files).")
    else:
        include_config = not (target / "config.yaml").is_file() or bool(args.reset_config)
        changes = compute_changes(source, target, include_config=include_config)
        if not changes:
            print(f"Already up to date (Yasbrutalist v{version}) at {target}.")
            return 0
        for change in changes:
            print(f"  {change['relative'].as_posix()}")
        if args.dry_run:
            print(f"[dry-run] Would sync {len(changes)} files for Yasbrutalist v{version} into {target}.")
            return 0
        replaced = [c["relative"] for c in changes if c["exists"]]
        legacy_files: list[Path] = []
        for mod in LEGACY_WIDGET_SHELL_DIRS:
            legacy_dir = target / "widgets" / mod
            if legacy_dir.is_dir():
                for item in legacy_dir.rglob("*"):
                    if item.is_file():
                        legacy_files.append(item.relative_to(target))
        bs_root = target / "shell" / "BrutShell"
        if bs_root.is_dir():
            for item in bs_root.iterdir():
                if item.is_file() and item.name not in BRUTSHELL_ROOT_FILES:
                    legacy_files.append(item.relative_to(target))
            legacy_settings = bs_root / "settings"
            if legacy_settings.is_dir():
                for item in legacy_settings.rglob("*"):
                    if item.is_file():
                        legacy_files.append(item.relative_to(target))
        to_backup = replaced + legacy_files
        if to_backup:
            backup_dir = make_backup(target, backup_root, "update", to_backup, info)
            if backup_dir:
                print(f"Backup saved to {backup_dir}")
        target.mkdir(parents=True, exist_ok=True)
        copy_changes(changes)
        for mod in LEGACY_WIDGET_SHELL_DIRS:
            legacy_dir = target / "widgets" / mod
            if legacy_dir.is_dir():
                shutil.rmtree(legacy_dir)
        if bs_root.is_dir():
            for item in bs_root.iterdir():
                if item.is_file() and item.name not in BRUTSHELL_ROOT_FILES:
                    item.unlink()
            legacy_settings = bs_root / "settings"
            if legacy_settings.is_dir():
                shutil.rmtree(legacy_settings)
        write_install_meta(target, version)
        verb = "Installed" if info["kind"] == "empty" else "Updated"
        print(f"{verb} Yasbrutalist v{version} at {target} ({len(changes)} files).")

    if args.reload:
        ok, msg = reload_yasb()
        print(msg)
        if not ok:
            return 1
    return 0


def cmd_update(args: argparse.Namespace) -> int:
    target = detect_yasb_config(args.target)
    info = inspect_target(target)
    if args.latest and args.repo != REPO:
        raise ValueError("Only official releases can be installed with --latest.")
    if args.check:
        cmd_check(args)
    if info["kind"] == "other":
        print(
            f"Target {target} contains a different shell ({info['title']}). "
            "Run `yasbrutalist install --replace` to back it up and switch to Yasbrutalist.",
            file=sys.stderr,
        )
        return 2
    args.replace = False
    args.reset_config = False
    args.yes = False
    if args.latest:
        from .updates import apply_latest
        return apply_latest(args, target, info)
    return cmd_install(args)


def cmd_check(args: argparse.Namespace) -> int:
    source = shell_source_dir()
    target = detect_yasb_config(args.target)
    local_pkg = bundled_version(source)
    info = inspect_target(target)
    changes = compute_changes(source, target, include_config=not (target / "config.yaml").is_file()) if info["kind"] != "other" else []
    release = fetch_latest_release(repo=args.repo, timeout=args.timeout)

    status = "unknown"
    remote_tag = release.get("tag") if release.get("ok") else None
    cmp_base = info["version"] if info["kind"] == "yasbrutalist" and info["version"] != "unknown" else local_pkg
    if remote_tag:
        cmp_val = compare_versions(remote_tag, cmp_base)
        if cmp_val is not None:
            status = "update-available" if cmp_val > 0 else "up-to-date"
    elif release.get("status") == 404:
        status = "no-public-release"
    else:
        status = "check-failed"

    payload = {
        "target": str(target),
        "installedKind": info["kind"],
        "installedShell": info["title"],
        "installedVersion": info["version"],
        "packageVersion": local_pkg,
        "localPendingFiles": len(changes),
        "remoteStatus": status,
        "latestRelease": remote_tag,
        "managerUpdateAvailable": compare_versions(remote_tag or "", local_pkg) == 1,
        "releaseUrl": release.get("url"),
        "releaseError": release.get("error"),
    }
    if getattr(args, "json", False):
        print(json.dumps(payload, indent=2))
        return 0

    print(f"YASB config:      {target}")
    print(f"Installed shell:  {info['title'] or 'None'} ({info['kind']}" + (f", v{info['version']}" if info["version"] else "") + ")")
    print(f"CLI package:      Yasbrutalist v{local_pkg}")
    if info["kind"] == "yasbrutalist":
        if changes:
            print(f"Local sync:       {len(changes)} file(s) differ from this package. Run `yasbrutalist update --reload`.")
        else:
            print("Local sync:       Installed files match this package.")
    elif info["kind"] == "other":
        print("Local sync:       Different shell installed. Run `yasbrutalist install --replace` to back it up and switch.")
    else:
        print("Local sync:       Config folder is empty. Run `yasbrutalist install`.")

    if payload["managerUpdateAvailable"]:
        print("Manager update:   yasbrutalist self-update")
    if status == "update-available":
        print(f"GitHub release:   Update available ({remote_tag}) -> {release.get('url')}")
        if args.repo == REPO:
            print("Update shell:    yasbrutalist update --latest --reload")
    elif status == "up-to-date":
        print(f"GitHub release:   Up to date ({remote_tag}).")
    elif status == "no-public-release":
        print("GitHub release:   No public stable release published yet (404).")
    else:
        print(f"GitHub release:   Could not check releases ({release.get('error')}).")
    return 0


def cmd_status(args: argparse.Namespace) -> int:
    source = shell_source_dir()
    target = detect_yasb_config(args.target)
    backup_root = default_backup_root(args.backup_dir)
    info = inspect_target(target)
    changes = compute_changes(source, target, include_config=not (target / "config.yaml").is_file()) if info["kind"] != "other" else []
    backups = list_backups(backup_root)
    payload = {
        "target": str(target),
        "installedKind": info["kind"],
        "installedShell": info["title"],
        "installedVersion": info["version"],
        "packageVersion": bundled_version(source),
        "pendingFiles": len(changes),
        "backupDir": str(backup_root),
        "backupCount": len(backups),
        "latestBackup": backups[0]["name"] if backups else None,
    }
    if args.json:
        print(json.dumps(payload, indent=2))
        return 0
    print(f"Target config:  {target}")
    print(f"Installed:      {info['title'] or 'None'} ({info['kind']}" + (f", v{info['version']}" if info["version"] else "") + ")")
    print(f"Package:        Yasbrutalist v{payload['packageVersion']}")
    if info["kind"] == "yasbrutalist":
        print(f"Pending sync:   {len(changes)} file(s)")
    print(f"Backups:        {len(backups)} in {backup_root}" + (f" (latest: {backups[0]['name']})" if backups else ""))
    return 0


def cmd_backup(args: argparse.Namespace) -> int:
    target = detect_yasb_config(args.target)
    backup_root = default_backup_root(args.backup_dir)
    info = inspect_target(target)
    files = collect_target_files(target)
    if not files:
        print(f"Nothing to back up in {target}.")
        return 1
    folder = make_backup(target, backup_root, "manual", files, info)
    print(f"Backed up {len(files)} files from {target} to {folder}")
    return 0


def cmd_backups(args: argparse.Namespace) -> int:
    backup_root = default_backup_root(args.backup_dir)
    backups = list_backups(backup_root)
    if not backups:
        print(f"No backups found in {backup_root}.")
        return 0
    for item in backups:
        meta = item["meta"]
        print(
            f"{item['name']}   [{meta.get('kind', 'unknown')}]   "
            f"{meta.get('previousShell', 'unknown')}   ({meta.get('fileCount', 0)} files)"
        )
    return 0


def cmd_restore(args: argparse.Namespace) -> int:
    target = detect_yasb_config(args.target)
    backup_root = default_backup_root(args.backup_dir)
    backups = list_backups(backup_root)
    if not backups:
        print(f"No backups found in {backup_root}.", file=sys.stderr)
        return 1

    chosen = None
    if args.latest or not args.name:
        if not args.latest and not args.name:
            print("Specify a backup name (see `yasbrutalist backups`) or pass --latest.", file=sys.stderr)
            return 2
        chosen = backups[0]
    else:
        chosen = next((b for b in backups if b["name"] == args.name), None)
        if not chosen:
            print(f"Backup '{args.name}' not found in {backup_root}.", file=sys.stderr)
            return 1

    meta = chosen["meta"]
    files_root: Path = chosen["filesRoot"]
    rel_files = [p.relative_to(files_root) for p in sorted(files_root.rglob("*")) if p.is_file()]
    ensure_disjoint(target, backup_root)
    if target.parent == target or target == Path.home().resolve():
        raise ValueError("Choose a dedicated YASB configuration folder.")
    if not rel_files or (meta.get("files") is not None and
                         set(meta["files"]) != {rel.as_posix() for rel in rel_files}):
        raise ValueError("Backup is empty or incomplete. Restore cancelled.")
    if not meta.get("kind"):
        raise ValueError("Backup metadata is invalid.")
    for rel in rel_files:
        if not (files_root / rel).resolve().is_relative_to(backup_root.resolve()) or not (target / rel).resolve().is_relative_to(target.resolve()):
            raise ValueError(f"Unsafe restore path: {rel}")
        if "hashes" in meta and sha256_file(files_root / rel) != meta["hashes"].get(rel.as_posix()):
            raise ValueError(f"Backup checksum mismatch for {rel}. Restore cancelled.")
    full_restore = meta.get("kind") in ("replace", "manual", "pre-restore", "yasb-addon")
    print(f"Restore backup {chosen['name']} ({meta.get('kind')}, {len(rel_files)} files) -> {target}")
    if args.dry_run:
        print("[dry-run] No files modified.")
        return 0
    if not args.yes and not confirm_prompt(f"Restore backup {chosen['name']} into {target}?"):
        print("Cancelled.")
        return 2

    # Safety snapshot before overwriting live config
    current_files = collect_target_files(target)
    if current_files:
        safety = make_backup(target, backup_root, "pre-restore", current_files, inspect_target(target))
        if safety:
            print(f"Safety backup saved to {safety}")

    if full_restore:
        clear_shell_artifacts(target)
    target.mkdir(parents=True, exist_ok=True)
    for rel in rel_files:
        dst = target / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(files_root / rel, dst)
    print(f"Restored {len(rel_files)} files into {target}.")
    if args.reload:
        ok, msg = reload_yasb()
        print(msg)
        if not ok:
            return 1
    return 0


def launch_manager(args: argparse.Namespace | None = None) -> int:
    try:
        from .gui import run
    except ModuleNotFoundError as exc:
        if not (exc.name or "").startswith("PyQt6"):
            raise
        message = "Install the gui extra (PyQt6) or download the portable Windows Manager from GitHub Releases."
        if sys.stderr is not None:
            print(message, file=sys.stderr)
        elif sys.platform == "win32":
            import ctypes
            ctypes.windll.user32.MessageBoxW(0, message, "Yasbrutalist", 0x30)
        return 1
    return run(getattr(args, "target", None), getattr(args, "backup_dir", None))


def build_parser() -> argparse.ArgumentParser:
    from . import manager, updates
    parser = argparse.ArgumentParser(
        prog="yasbrutalist",
        description="Install, replace, update, check, and back up the Yasbrutalist shell for YASB 3.",
    )
    parser.add_argument("-V", "--version", action="version", version=f"yasbrutalist {bundled_version()}")
    sub = parser.add_subparsers(dest="command")

    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("-t", "--target", help="YASB config directory (defaults to `yasbc -c` or ~/.config/yasb)")
    common.add_argument("--backup-dir", help="Backup root directory (defaults to ~/.config/yasb-backups)")

    upgrade = sub.add_parser("self-update", help="Get the latest Windows manager installer or portable copy")
    upgrade.add_argument("--destination", help="Parent directory for the portable manager")
    upgrade.add_argument("-y", "--yes", action="store_true", help="Confirm the update")
    upgrade.set_defaults(func=updates.upgrade)
    gui = sub.add_parser("gui", parents=[common], help="Open the single-instance Windows Manager")
    gui.set_defaults(func=launch_manager)
    diag = sub.add_parser("diagnose", aliases=["diagnostics", "doctor"], parents=[common],
                          help="Check YASB responsiveness, YAML and bundled file differences")
    diag.add_argument("--json", action="store_true")
    diag.set_defaults(func=manager.diagnose)
    for action in manager.ACTIONS:
        command = sub.add_parser(action, help=action.capitalize() + " YASB in the current Windows session")
        if action == "kill":
            command.add_argument("-y", "--yes", action="store_true", help="Confirm forced exit")
        command.set_defaults(func=manager.run_action)

    p_install = sub.add_parser("install", aliases=["apply"], parents=[common], help="Install Yasbrutalist, replacing an existing shell after backing it up")
    p_install.add_argument("--replace", action="store_true", help="Replace a non-Yasbrutalist shell without prompting (backs it up first)")
    p_install.add_argument("--reset-config", action="store_true", help="Also back up and reset config.yaml to starter defaults")
    p_install.add_argument("--dry-run", action="store_true", help="Preview changes without modifying files")
    p_install.add_argument("--reload", action="store_true", help="Reload running YASB after installing")
    p_install.add_argument("-y", "--yes", action="store_true", help="Skip confirmation prompts")
    p_install.set_defaults(func=cmd_install)

    p_update = sub.add_parser("update", parents=[common], help="Update an existing Yasbrutalist install while keeping config.yaml")
    p_update.add_argument("--latest", action="store_true", help="Download and verify the latest stable shell from GitHub")
    p_update.add_argument("--expected-tag", help=argparse.SUPPRESS)
    p_update.add_argument("--check", action="store_true", help="Also check GitHub for a newer release before syncing")
    p_update.add_argument("--repo", default=REPO, help="GitHub repository for release check")
    p_update.add_argument("--timeout", type=float, default=10.0, help="Release check timeout in seconds")
    p_update.add_argument("--dry-run", action="store_true", help="Preview changed files without copying")
    p_update.add_argument("--reload", action="store_true", help="Reload running YASB after updating")
    p_update.set_defaults(func=cmd_update)

    p_check = sub.add_parser("check", parents=[common], help="Check installed shell, local sync diff, and GitHub releases")
    p_check.add_argument("--repo", default=REPO, help="GitHub repository (owner/name)")
    p_check.add_argument("--timeout", type=float, default=10.0, help="HTTP timeout in seconds")
    p_check.add_argument("--json", action="store_true", help="Output machine-readable JSON")
    p_check.set_defaults(func=cmd_check)

    p_status = sub.add_parser("status", parents=[common], help="Show active YASB config shell status and backups")
    p_status.add_argument("--json", action="store_true", help="Output machine-readable JSON")
    p_status.set_defaults(func=cmd_status)

    p_backup = sub.add_parser("backup", parents=[common], help="Back up the current YASB config folder")
    p_backup.set_defaults(func=cmd_backup)

    p_backups = sub.add_parser("backups", parents=[common], help="List saved shell backups")
    p_backups.set_defaults(func=cmd_backups)

    p_restore = sub.add_parser("restore", parents=[common], help="Restore a previously backed-up shell")
    p_restore.add_argument("name", nargs="?", help="Backup folder name from `yasbrutalist backups`")
    p_restore.add_argument("--latest", action="store_true", help="Restore the most recent backup")
    p_restore.add_argument("--dry-run", action="store_true", help="Preview restore without modifying files")
    p_restore.add_argument("--reload", action="store_true", help="Reload running YASB after restoring")
    p_restore.add_argument("-y", "--yes", action="store_true", help="Skip confirmation prompts")
    p_restore.set_defaults(func=cmd_restore)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    if not getattr(args, "func", None):
        parser.print_help()
        return 0
    try:
        from .manager import ACTIONS, operation_lock
        writes = args.command in (*ACTIONS, "self-update", "apply", "install", "update", "restore", "backup")
        with operation_lock() if writes and not getattr(args, "dry_run", False) else nullcontext():
            return int(args.func(args))
    except (ValueError, RuntimeError, OSError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
