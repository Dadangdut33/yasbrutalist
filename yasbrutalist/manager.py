"""Shared service and health checks for the console and desktop manager."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path

from . import cli, updates

ACTIONS = ("start", "stop", "restart", "reload", "kill")
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
INNO_APP_ID = "{92BF9568-A32A-4577-8AAB-00C9287C5AF6}_is1"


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


def _tool_version(exe: str | None, args: tuple[str, ...] = ("--version",)) -> str:
    if not exe:
        return ""
    try:
        proc = subprocess.run(
            [exe, *args],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
            creationflags=NO_WINDOW, timeout=4, check=False,
        )
        out = (proc.stdout or proc.stderr or "").strip()
        return out.splitlines()[0].strip() if out else ""
    except (OSError, subprocess.SubprocessError):
        return ""


def _windows_info() -> tuple[int, str]:
    if sys.platform != "win32":
        return 0, sys.platform
    build = getattr(sys.getwindowsversion(), "build", 0)
    display = ""
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Windows NT\CurrentVersion") as key:
            try:
                reg_build, _ = winreg.QueryValueEx(key, "CurrentBuildNumber")
                build = int(reg_build)
            except (OSError, ValueError):
                pass
            try:
                display, _ = winreg.QueryValueEx(key, "DisplayVersion")
            except OSError:
                pass
    except OSError:
        pass
    name = "Windows 11" if build >= 22000 else "Windows 10"
    if display:
        return build, f"{name} {display} (Build {build})"
    return build, f"{name} (Build {build})"


def _installed_font_names() -> list[str]:
    if sys.platform != "win32":
        return []
    import winreg
    names: list[str] = []
    subkey = r"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts"
    for hive in (winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER):
        try:
            with winreg.OpenKey(hive, subkey) as key:
                idx = 0
                while True:
                    try:
                        val_name, _, _ = winreg.EnumValue(key, idx)
                        names.append(str(val_name))
                        idx += 1
                    except OSError:
                        break
        except OSError:
            continue
    return names


def _detect_manager_gui(yb_cli_path: str | None) -> tuple[str, str, str]:
    """Return (exe_path, version, distribution_label) for Yasbrutalist Manager GUI."""
    if getattr(sys, "frozen", False):
        exe = Path(sys.executable)
        if exe.name.lower() == "yasbrutalist manager.exe" or (exe.parent / "Yasbrutalist Manager.exe").is_file():
            target_exe = exe if exe.name.lower() == "yasbrutalist manager.exe" else (exe.parent / "Yasbrutalist Manager.exe")
            kind = "Setup" if (target_exe.parent / "installed.flag").is_file() else "Portable"
            return str(target_exe), cli.bundled_version(), kind
    if sys.platform == "win32":
        import winreg
        for hive, sub in (
            (winreg.HKEY_CURRENT_USER, rf"Software\Microsoft\Windows\CurrentVersion\Uninstall\{INNO_APP_ID}"),
            (winreg.HKEY_LOCAL_MACHINE, rf"Software\Microsoft\Windows\CurrentVersion\Uninstall\{INNO_APP_ID}"),
            (winreg.HKEY_LOCAL_MACHINE, rf"Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\{INNO_APP_ID}"),
        ):
            try:
                with winreg.OpenKey(hive, sub) as key:
                    loc, _ = winreg.QueryValueEx(key, "InstallLocation")
                    cand = Path(str(loc)) / "Yasbrutalist Manager.exe"
                    if cand.is_file():
                        ver = ""
                        try:
                            ver, _ = winreg.QueryValueEx(key, "DisplayVersion")
                        except OSError:
                            pass
                        return str(cand), str(ver), "Setup"
            except OSError:
                continue
    candidates: list[Path] = []
    local_app = os.environ.get("LOCALAPPDATA")
    if local_app:
        candidates.append(Path(local_app) / "Programs" / "Yasbrutalist" / "Yasbrutalist Manager.exe")
        candidates.append(Path(local_app) / "Yasbrutalist" / "Yasbrutalist Manager.exe")
    prog_files = os.environ.get("ProgramFiles")
    if prog_files:
        candidates.append(Path(prog_files) / "Yasbrutalist" / "Yasbrutalist Manager.exe")
    if yb_cli_path:
        candidates.append(Path(yb_cli_path).parent / "Yasbrutalist Manager.exe")
    for cand in candidates:
        if cand.is_file():
            kind = "Setup" if (cand.parent / "installed.flag").is_file() else "Portable"
            ver = ""
            for mf in (cand.parent / "installed.flag", cand.parent / "_internal" / "yasbrutalist" / "shell" / "manifest.json"):
                if mf.is_file():
                    try:
                        data = json.loads(mf.read_text(encoding="utf-8-sig"))
                        if data.get("shellVersion"):
                            ver = str(data["shellVersion"])
                            break
                    except (OSError, json.JSONDecodeError):
                        pass
            return str(cand), ver, kind
    return "", "", ""


def check_tools(bars: dict | None = None) -> list[dict]:
    """Mirror the bar Settings Diagnostics tool & environment checks in parallel."""
    yasbc_path = shutil.which("yasbc.exe") or shutil.which("yasbc") or ""
    if not yasbc_path and Path(r"C:\Program Files\YASB\yasbc.exe").is_file():
        yasbc_path = r"C:\Program Files\YASB\yasbc.exe"
    yb_cli_path = shutil.which("yasbrutalist.exe") or shutil.which("yasbrutalist") or ""
    yb_cli_source = "on PATH" if yb_cli_path else ""
    mgr_exe, mgr_ver, mgr_kind = _detect_manager_gui(yb_cli_path)
    if not yb_cli_path and mgr_exe:
        sibling_cli = Path(mgr_exe).parent / "yasbrutalist.exe"
        if sibling_cli.is_file():
            yb_cli_path = str(sibling_cli)
            yb_cli_source = "bundled with Manager"

    matugen_path = shutil.which("matugen") or ""
    uv_path = shutil.which("uv") or ""
    uvx_path = shutil.which("uvx") or ""
    pipx_path = shutil.which("pipx") or ""
    python_path = shutil.which("python") or ""
    git_path = shutil.which("git") or ""
    pwsh_path = shutil.which("pwsh") or ""
    winps_path = shutil.which("powershell") or ""

    probe_targets: dict[str, tuple[str, tuple[str, ...]]] = {}
    if yasbc_path:
        probe_targets["yasb"] = (yasbc_path, ("--version",))
    if yb_cli_path:
        probe_targets["yasbrutalistCli"] = (yb_cli_path, ("--version",))
    if matugen_path:
        probe_targets["matugen"] = (matugen_path, ("--version",))
    if uv_path or uvx_path:
        probe_targets["uvx"] = (uv_path or uvx_path, ("--version",))
    if pipx_path:
        probe_targets["pipx"] = (pipx_path, ("--version",))
    if python_path:
        probe_targets["python"] = (python_path, ("--version",))
    if git_path:
        probe_targets["git"] = (git_path, ("--version",))

    versions: dict[str, str] = {}
    if probe_targets:
        with ThreadPoolExecutor(max_workers=min(6, len(probe_targets))) as pool:
            futures = {k: pool.submit(_tool_version, exe, args) for k, (exe, args) in probe_targets.items()}
            for k, fut in futures.items():
                try:
                    versions[k] = fut.result(timeout=5)
                except Exception:
                    versions[k] = ""

    build, product_name = _windows_info()
    fonts = _installed_font_names()
    has_jb = any("jetbrains" in f.lower() and "mono" in f.lower() for f in fonts)
    has_cascadia = any("cascadia" in f.lower() and "mono" in f.lower() for f in fonts)
    has_fluent = any("segoe fluent icons" in f.lower() for f in fonts)

    yasb_state = (bars or {}).get("state") or ""
    yasb_detail = "YASB 3 CLI not found on PATH."
    if yasbc_path:
        parts = [p for p in (versions.get("yasb", ""), yasb_state) if p]
        yasb_detail = " · ".join(parts) if parts else "Installed"

    if mgr_exe:
        mgr_status = "ok"
        mgr_detail = " · ".join(p for p in (f"v{mgr_ver}" if mgr_ver else "Installed", mgr_kind) if p)
    elif updates.distribution() == "python":
        mgr_status = "ok"
        mgr_detail = f"v{cli.bundled_version()} · Python GUI ({sys.executable})"
    else:
        mgr_status = "missing"
        mgr_detail = "Not detected · Optional Windows desktop app for updates, backups & diagnostics"

    tools = [
        {
            "id": "yasb", "name": "YASB 3 & yasbc CLI", "category": "Required",
            "status": "ok" if yasbc_path else "missing",
            "detail": yasb_detail, "path": yasbc_path, "installCmd": "winget install AmN.yasb",
        },
        {
            "id": "managerGui", "name": "Yasbrutalist Manager (Desktop GUI)", "category": "Optional",
            "status": mgr_status, "detail": mgr_detail, "path": mgr_exe or (sys.executable if mgr_status == "ok" else ""),
            "installCmd": "uvx --from git+https://github.com/Dadangdut33/yasbrutalist.git yasbrutalist-manager",
        },
        {
            "id": "yasbrutalistCli", "name": "Yasbrutalist CLI (yasbrutalist)", "category": "Optional",
            "status": "ok" if yb_cli_path else "missing",
            "detail": (" · ".join(p for p in (versions.get("yasbrutalistCli") or "Installed", yb_cli_source) if p)
                       if yb_cli_path else "Not installed · Optional CLI for terminal updates, backups & diagnostics"),
            "path": yb_cli_path,
            "installCmd": "uv tool install git+https://github.com/Dadangdut33/yasbrutalist.git",
        },
        {
            "id": "dwm", "name": "Windows Backdrop (Mica / Acrylic)", "category": "Recommended",
            "status": "ok" if build >= 22621 else "warn" if build >= 22000 else "missing",
            "detail": (f"{product_name} · Blur, Acrylic, Mica & Mica Alt supported" if build >= 22621 else
                       f"{product_name} · Upgrade to 22H2+ for full Mica Alt & Acrylic" if build >= 22000 else
                       f"{product_name} · Windows 11 22H2+ needed for system backdrop materials"),
            "path": "", "installCmd": "",
        },
        {
            "id": "fonts", "name": "Fonts (JetBrains Mono & Fluent Icons)", "category": "Recommended",
            "status": "ok" if (has_fluent and (has_jb or has_cascadia)) else "warn" if has_fluent else "missing",
            "detail": (f"Segoe Fluent Icons: {'Yes' if has_fluent else 'Missing'} · "
                       f"JetBrains Mono: {'Yes' if has_jb else 'No (fallback)'} · "
                       f"Cascadia Mono: {'Yes' if has_cascadia else 'No'}"),
            "path": "", "installCmd": "winget install DEVCOM.JetBrainsMonoNerdFont",
        },
        {
            "id": "matugen", "name": "Matugen (Wallpaper color generator)", "category": "Optional",
            "status": "ok" if matugen_path else "missing",
            "detail": (versions.get("matugen") or "Installed") if matugen_path else "Not installed · Needed only for dynamic wallpaper color palettes",
            "path": matugen_path, "installCmd": "cargo install matugen",
        },
        {
            "id": "uvx", "name": "uv / uvx (One-command CLI updater)", "category": "Recommended",
            "status": "ok" if (uvx_path or uv_path) else "missing",
            "detail": (versions.get("uvx") or "Installed") if (uvx_path or uv_path) else "Not installed · Recommended for one-command updates and rollbacks",
            "path": uvx_path or uv_path, "installCmd": "winget install astral-sh.uv",
        },
        {
            "id": "pipx", "name": "pipx (Global Python CLI installer)", "category": "Optional",
            "status": "ok" if pipx_path else "missing",
            "detail": (f"pipx {versions['pipx']}" if versions.get("pipx") else "Installed") if pipx_path else "Not installed · Optional alternative to uvx",
            "path": pipx_path, "installCmd": "pip install --user pipx",
        },
        {
            "id": "python", "name": "Python 3", "category": "Optional",
            "status": "ok" if python_path else "missing",
            "detail": (versions.get("python") or "Installed") if python_path else "Not installed · Needed for pipx or local checkout scripts",
            "path": python_path, "installCmd": "winget install Python.Python.3.12",
        },
        {
            "id": "git", "name": "Git", "category": "Optional",
            "status": "ok" if git_path else "missing",
            "detail": (versions.get("git") or "Installed") if git_path else "Not installed · Needed for installing directly from GitHub via uvx/pipx",
            "path": git_path, "installCmd": "winget install Git.Git",
        },
        {
            "id": "powershell", "name": "PowerShell (Backdrop, Processes & Updater)", "category": "Required",
            "status": "ok" if (winps_path or pwsh_path) else "missing",
            "detail": ("Windows PowerShell" + (" · PowerShell 7 also available" if pwsh_path else ""))
                      if winps_path else ("PowerShell 7 available" if pwsh_path else "PowerShell not found on PATH"),
            "path": winps_path or pwsh_path, "installCmd": "",
        },
    ]
    return tools


def inspect_log(log_path: Path) -> dict:
    summary = {
        "exists": False, "totalLines": 0, "errorCount": 0,
        "crashCount": 0, "bindingLoops": 0, "timerWarnCount": 0, "lastError": "",
    }
    if not log_path.is_file():
        return summary
    summary["exists"] = True
    try:
        size = log_path.stat().st_size
        with log_path.open("rb") as handle:
            if size > 512 * 1024:
                handle.seek(size - 512 * 1024)
            chunk = handle.read().decode("utf-8", errors="replace")
        lines = chunk.splitlines()[-1500:]
    except OSError:
        return summary
    summary["totalLines"] = len(lines)
    for ln in lines:
        low = ln.lower()
        if "registertimer" in low:
            summary["timerWarnCount"] += 1
        elif "fatal exception" in low or "access violation" in low:
            summary["crashCount"] += 1
            summary["lastError"] = ln.strip()
        elif "binding loop" in low:
            summary["bindingLoops"] += 1
        elif "[error]" in low:
            summary["errorCount"] += 1
            summary["lastError"] = ln.strip()
    return summary


def report(target: Path, backup_root: Path, include_tools: bool = True) -> dict:
    import yaml

    info = cli.inspect_target(target)
    cfg = target / "config.yaml"
    issues = []
    config = "Missing config.yaml"
    auto_update = True
    if cfg.is_file():
        try:
            raw_cfg = cfg.read_text(encoding="utf-8-sig")
            first_line = raw_cfg.splitlines()[:1]
            if first_line and first_line[0].startswith("# Yasbrutalist v1 "):
                try:
                    hdr = json.loads(first_line[0][18:])
                    if isinstance(hdr, dict) and "autoUpdateCheck" in hdr:
                        auto_update = bool(hdr["autoUpdateCheck"])
                except json.JSONDecodeError:
                    pass
            loader = getattr(yaml, "CSafeLoader", yaml.SafeLoader)
            data = yaml.load(raw_cfg, Loader=loader)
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
    log_path = target / "yasb.log"
    tools = check_tools(bars) if include_tools else []
    log_health = inspect_log(log_path) if include_tools else None
    return {
        "target": str(target), "backupDir": str(backup_root), "yasbc": command,
        "installedKind": info["kind"], "installedShell": info["title"],
        "installedVersion": info["version"], "packageVersion": cli.bundled_version(),
        "autoUpdateCheck": auto_update,
        "config": config, "yasb": bars, "issues": issues,
        "log": str(log_path) if log_path.is_file() else None,
        "changes": [item["relative"].as_posix() for item in changes],
        "tools": tools,
        "logHealth": log_health,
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
    tools = data.get("tools") or []
    if tools:
        ok_n = sum(1 for t in tools if t.get("status") == "ok")
        warn_n = sum(1 for t in tools if t.get("status") == "warn")
        miss_n = sum(1 for t in tools if t.get("status") == "missing")
        lines.extend(["", f"Tools & environment ({ok_n} ready, {warn_n} attention, {miss_n} missing)"])
        for t in tools:
            st = str(t.get("status") or "missing").upper()
            cat = t.get("category") or "Optional"
            detail = t.get("detail") or ""
            lines.append(f"  [{st:<7}] {t['name']} ({cat}) — {detail}")
    log_health = data.get("logHealth")
    if isinstance(log_health, dict) and log_health.get("exists"):
        lines.extend([
            "",
            f"Log health (last {log_health['totalLines']} lines): "
            f"errors={log_health['errorCount']} crashes={log_health['crashCount']} "
            f"bindingLoops={log_health['bindingLoops']} timerWarnings={log_health['timerWarnCount']}",
        ])
        if log_health.get("lastError"):
            lines.append(f"  Last error: {log_health['lastError']}")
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
