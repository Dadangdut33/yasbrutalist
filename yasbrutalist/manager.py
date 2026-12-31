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


def _native_health_json() -> str | None:
    """Fast Win32 ctypes probe matching scripts/bar-health.ps1 without spawning PowerShell."""
    if sys.platform != "win32":
        return None
    try:
        import ctypes
        from ctypes import wintypes

        kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
        user32 = ctypes.WinDLL("user32", use_last_error=True)

        TH32CS_SNAPPROCESS = 0x00000002
        INVALID_HANDLE_VALUE = ctypes.c_void_p(-1).value
        SMTO_ABORTIFHUNG = 0x0002

        class PROCESSENTRY32W(ctypes.Structure):
            _fields_ = [
                ("dwSize", wintypes.DWORD),
                ("cntUsage", wintypes.DWORD),
                ("th32ProcessID", wintypes.DWORD),
                ("th32DefaultHeapID", ctypes.c_size_t),
                ("th32ModuleID", wintypes.DWORD),
                ("cntThreads", wintypes.DWORD),
                ("th32ParentProcessID", wintypes.DWORD),
                ("pcPriClassBase", wintypes.LONG),
                ("dwFlags", wintypes.DWORD),
                ("szExeFile", wintypes.WCHAR * 260),
            ]

        kernel32.CreateToolhelp32Snapshot.argtypes = [wintypes.DWORD, wintypes.DWORD]
        kernel32.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
        kernel32.Process32FirstW.argtypes = [wintypes.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
        kernel32.Process32FirstW.restype = wintypes.BOOL
        kernel32.Process32NextW.argtypes = [wintypes.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
        kernel32.Process32NextW.restype = wintypes.BOOL
        kernel32.CloseHandle.argtypes = [wintypes.HANDLE]
        kernel32.CloseHandle.restype = wintypes.BOOL
        kernel32.ProcessIdToSessionId.argtypes = [wintypes.DWORD, ctypes.POINTER(wintypes.DWORD)]
        kernel32.ProcessIdToSessionId.restype = wintypes.BOOL

        my_session = wintypes.DWORD(0)
        if not kernel32.ProcessIdToSessionId(os.getpid(), ctypes.byref(my_session)):
            return None

        yasb_pids: list[int] = []
        snap = kernel32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
        if not snap or snap == INVALID_HANDLE_VALUE:
            return None
        try:
            entry = PROCESSENTRY32W()
            entry.dwSize = ctypes.sizeof(PROCESSENTRY32W)
            ok = kernel32.Process32FirstW(snap, ctypes.byref(entry))
            while ok:
                if entry.szExeFile.lower() == "yasb.exe":
                    sess = wintypes.DWORD(0)
                    if kernel32.ProcessIdToSessionId(entry.th32ProcessID, ctypes.byref(sess)):
                        if sess.value == my_session.value:
                            yasb_pids.append(int(entry.th32ProcessID))
                ok = kernel32.Process32NextW(snap, ctypes.byref(entry))
        finally:
            kernel32.CloseHandle(snap)

        if not yasb_pids:
            return "[]"

        pid_set = set(yasb_pids)
        stats: dict[int, dict[str, int]] = {
            pid: {"total": 0, "visible": 0, "first": 0} for pid in yasb_pids
        }

        WNDENUMPROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
        user32.EnumWindows.argtypes = [WNDENUMPROC, wintypes.LPARAM]
        user32.EnumWindows.restype = wintypes.BOOL
        user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
        user32.GetWindowThreadProcessId.restype = wintypes.DWORD
        user32.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
        user32.GetWindowTextW.restype = ctypes.c_int
        user32.IsWindowVisible.argtypes = [wintypes.HWND]
        user32.IsWindowVisible.restype = wintypes.BOOL
        user32.SendMessageTimeoutW.argtypes = [
            wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM,
            wintypes.UINT, wintypes.UINT, ctypes.POINTER(ctypes.c_size_t),
        ]
        user32.SendMessageTimeoutW.restype = ctypes.c_size_t

        title_buf = ctypes.create_unicode_buffer(64)

        @WNDENUMPROC
        def _visit(hwnd, _lparam):
            pid = wintypes.DWORD(0)
            user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            info = stats.get(int(pid.value))
            if info is not None:
                length = user32.GetWindowTextW(hwnd, title_buf, 64)
                if length == 7 and title_buf.value == "YasbBar":
                    if info["total"] == 0:
                        info["first"] = int(hwnd)
                    info["total"] += 1
                    if user32.IsWindowVisible(hwnd):
                        info["visible"] += 1
            return True

        user32.EnumWindows(_visit, 0)

        results = []
        for pid in yasb_pids:
            info = stats[pid]
            responding = False
            if info["total"] > 0 and info["first"]:
                out = ctypes.c_size_t(0)
                responding = bool(
                    user32.SendMessageTimeoutW(
                        info["first"], 0, 0, 0, SMTO_ABORTIFHUNG, 500, ctypes.byref(out)
                    )
                )
            results.append({
                "pid": pid,
                "visible": info["visible"],
                "total": info["total"],
                "responding": responding,
            })
        return json.dumps(results, separators=(",", ":"))
    except Exception:
        return None


def control(action: str) -> str:
    if action not in (*ACTIONS, "health"):
        raise ValueError("Unknown YASB operation")
    if sys.platform != "win32":
        raise RuntimeError("YASB controls require Windows.")
    if action == "health":
        fast = _native_health_json()
        if fast is not None:
            return fast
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
            loader = getattr(yaml, "CSafeLoader", yaml.SafeLoader)
            data = yaml.load(cfg.read_text(encoding="utf-8-sig"), Loader=loader)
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
