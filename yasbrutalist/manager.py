"""Shared service and health checks for the console and desktop manager."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from contextlib import contextmanager
from pathlib import Path

from . import cli

ACTIONS = ("start", "stop", "restart", "reload", "kill")
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)


@contextmanager
def operation_lock():
    """Serialize file changes and process control across CLI and GUI launches."""
    if sys.platform != "win32":
        yield
        return
    import msvcrt
    root = cli.default_backup_root().parent
    root.mkdir(parents=True, exist_ok=True)
    with (root / "manager.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError as exc:
            raise RuntimeError("Another Yasbrutalist operation is still running.") from exc
        yield


def control(action: str) -> str:
    if action not in (*ACTIONS, "health"):
        raise ValueError("Unknown YASB operation")
    if sys.platform != "win32":
        raise RuntimeError("YASB controls require Windows.")
    script = Path(__file__).with_name("control.ps1")
    powershell = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    try:
        result = subprocess.run(
            [str(powershell), "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
             "-File", str(script), action],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
            creationflags=NO_WINDOW, timeout=90 if action in ("start", "restart") else 30,
        )
    except subprocess.TimeoutExpired as exc:
        raise RuntimeError(f"YASB {action} timed out. Check Diagnostics before retrying.") from exc
    if result.returncode:
        raise RuntimeError((result.stderr or result.stdout).strip() or f"YASB {action} failed.")
    return result.stdout.strip()


def health() -> dict:
    try:
        bars = json.loads(control("health"))
    except (ValueError, RuntimeError, OSError) as exc:
        return {"state": "Unknown", "processes": [], "error": str(exc)}
    if not bars:
        status = "Stopped"
    elif not all(bar["responding"] for bar in bars):
        status = "Unresponsive" if any(bar["total"] for bar in bars) else "No bar windows"
    elif not any(bar["visible"] for bar in bars):
        status = "Hidden"
    else:
        status = "Running"
    return {"state": status, "processes": bars}


def report(target: Path, backup_root: Path) -> dict:
    import yaml

    info = cli.inspect_target(target)
    cfg = target / "config.yaml"
    issues = []
    config = "Missing config.yaml"
    if cfg.is_file():
        try:
            data = yaml.safe_load(cfg.read_text(encoding="utf-8-sig"))
            if not isinstance(data, dict) or not isinstance(data.get("bars"), dict) or not data["bars"]:
                issues.append("No configured bars were found.")
                config = "No bars"
            else:
                config = f"Valid YAML · {len(data['bars'])} configured bars"
        except (yaml.YAMLError, OSError, UnicodeError) as exc:
            mark = getattr(exc, "problem_mark", None)
            config = f"Invalid YAML at line {mark.line+1}" if mark else "Could not read config.yaml"
            issues.append(config)
    elif info["kind"] != "empty":
        issues.append(config)
    source = cli.shell_source_dir()
    changes = [] if info["kind"] == "other" else cli.compute_changes(source, target, not cfg.exists())
    bars = health()
    command = shutil.which("yasbc.exe")
    if not command:
        issues.append("yasbc.exe was not found on PATH. Install YASB 3 or check PATH.")
    if bars["state"] not in ("Running", "Stopped"):
        issues.append(bars.get("error", "Check the YASB log and restart the bar."))
    if info["kind"] == "yasbrutalist" and changes:
        issues.append(f"{len(changes)} files differ from the bundled shell. Preview before applying.")
    if len(bars["processes"]) > 1:
        issues.append("Multiple YASB processes detected in this session.")
    if target.exists() and not os.access(target, os.W_OK):
        issues.append("The configuration directory is read-only.")
    return {
        "target": str(target), "backupDir": str(backup_root), "yasbc": command,
        "installedKind": info["kind"], "installedShell": info["title"],
        "installedVersion": info["version"], "packageVersion": cli.bundled_version(),
        "config": config, "yasb": bars, "issues": issues,
        "log": str(target / "yasb.log") if (target / "yasb.log").is_file() else None,
        "changes": [item["relative"].as_posix() for item in changes],
    }


def format_report(data: dict) -> str:
    lines = [
        f"YASB     {data['yasb']['state']}",
        f"Command  {data['yasbc'] or 'Missing'}",
        f"Folder   {data['target']}",
        f"Config   {data['config']}",
        f"Shell    {data['installedShell'] or 'None'}  {data['installedVersion'] or ''}",
        f"Bundle   {data['packageVersion']}",
        f"Backups  {data['backupDir']}",
        f"Log      {data['log'] or 'No log found'}",
    ]
    for bar in data["yasb"]["processes"]:
        lines.append(f"PID {bar['pid']}    {bar['visible']}/{bar['total']} bar windows visible, "
                     + ("responding" if bar["responding"] else "no response"))
    lines.extend(["", *(data["issues"] or ["No issues detected."])])
    if data["changes"]:
        lines.extend(["", "Files differing from the bundle", *data["changes"]])
    return "\n".join(lines)


def diagnose(args) -> int:
    data = report(cli.detect_yasb_config(args.target), cli.default_backup_root(args.backup_dir))
    print(json.dumps(data, indent=2) if args.json else format_report(data))
    return 0


def run_action(args) -> int:
    if args.command == "kill" and not args.yes and not cli.confirm_prompt("Force YASB to exit in this session?"):
        print("Cancelled. Use kill --yes to confirm.")
        return 2
    print(control(args.command))
    return 0
