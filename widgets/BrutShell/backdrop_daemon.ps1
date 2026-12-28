param(
    [Parameter(Mandatory = $true)][string]$CommandFile
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Runtime.InteropServices;

public static class YbBackdropDaemon {
    [StructLayout(LayoutKind.Sequential)]
    public struct MARGINS { public int cxLeftWidth, cxRightWidth, cyTopHeight, cyBottomHeight; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MONITORINFO {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct AccentPolicy {
        public int AccentState;
        public int AccentFlags;
        public uint GradientColor;
        public int AnimationId;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct WindowCompositionAttributeData {
        public int Attribute;
        public IntPtr Data;
        public int SizeOfData;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindowW(string lpClassName, string lpWindowName);

    [DllImport("user32.dll")]
    public static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WindowCompositionAttributeData data);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
    public static extern int GetWindowLong(IntPtr hwnd, int index);

    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int val, int size);

    [DllImport("dwmapi.dll")]
    public static extern int DwmExtendFrameIntoClientArea(IntPtr hwnd, ref MARGINS margins);

    [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
    public static extern bool PlaySoundW(string pszSound, IntPtr hmod, uint fdwSound);

    [DllImport("shell32.dll")]
    public static extern int SHQueryUserNotificationState(out int pquns);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern IntPtr GetDesktopWindow();

    [DllImport("user32.dll")]
    public static extern IntPtr GetShellWindow();

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hwnd, out RECT lpRect);

    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern bool GetMonitorInfoW(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassNameW(IntPtr hwnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextW(IntPtr hwnd, StringBuilder lpString, int nMaxCount);

    public static bool IsFullscreen() {
        try {
            int state = 0;
            if (SHQueryUserNotificationState(out state) == 0) {
                // QUNS_BUSY (2), QUNS_RUNNING_D3D_FULL_SCREEN (3), QUNS_PRESENTATION_MODE (4)
                if (state == 2 || state == 3 || state == 4) return true;
            }
            IntPtr hwnd = GetForegroundWindow();
            if (hwnd == IntPtr.Zero || hwnd == GetDesktopWindow() || hwnd == GetShellWindow()) return false;
            if (!IsWindowVisible(hwnd) || IsIconic(hwnd)) return false;

            var clsSb = new StringBuilder(128);
            GetClassNameW(hwnd, clsSb, clsSb.Capacity);
            string cls = clsSb.ToString();
            if (cls == "Progman" || cls == "WorkerW" || cls == "Shell_TrayWnd" || cls == "Shell_SecondaryTrayWnd"
                || cls == "Windows.UI.Core.CoreWindow" || cls == "NotifyIconOverflowWindow")
                return false;

            var titleSb = new StringBuilder(128);
            GetWindowTextW(hwnd, titleSb, titleSb.Capacity);
            string title = titleSb.ToString();
            if (title.StartsWith("Yasbrutalist", StringComparison.OrdinalIgnoreCase)
                || title.StartsWith("Desktop widget", StringComparison.OrdinalIgnoreCase))
                return false;

            RECT rc;
            if (!GetWindowRect(hwnd, out rc)) return false;
            IntPtr mon = MonitorFromWindow(hwnd, 2u); // MONITOR_DEFAULTTONEAREST
            if (mon == IntPtr.Zero) return false;
            var mi = new MONITORINFO { cbSize = Marshal.SizeOf(typeof(MONITORINFO)) };
            if (!GetMonitorInfoW(mon, ref mi)) return false;

            bool coversMonitor = rc.Left <= mi.rcMonitor.Left + 2
                && rc.Top <= mi.rcMonitor.Top + 2
                && rc.Right >= mi.rcMonitor.Right - 2
                && rc.Bottom >= mi.rcMonitor.Bottom - 2;
            if (!coversMonitor) return false;

            // Distinguish true fullscreen / borderless-fullscreen games & videos from normal maximized desktop windows
            int style = GetWindowLong(hwnd, -16); // GWL_STYLE
            const int WS_CAPTION = 0x00C00000;
            const int WS_POPUP = unchecked((int)0x80000000);
            bool borderlessOrPopup = (style & WS_CAPTION) != WS_CAPTION || (style & WS_POPUP) != 0;
            return borderlessOrPopup;
        } catch {
            return false;
        }
    }

    public static bool PlayWav(string path) {
        if (string.IsNullOrEmpty(path) || !File.Exists(path)) return false;
        // SND_FILENAME (0x20000) | SND_ASYNC (0x1) | SND_NODEFAULT (0x2)
        return PlaySoundW(path, IntPtr.Zero, 0x00020003u);
    }

    private static bool SetAccent(IntPtr hwnd, int state, int flags, uint abgr) {
        var accent = new AccentPolicy {
            AccentState = state,
            AccentFlags = flags,
            GradientColor = abgr,
            AnimationId = 0
        };
        int size = Marshal.SizeOf(accent);
        IntPtr ptr = Marshal.AllocHGlobal(size);
        try {
            Marshal.StructureToPtr(accent, ptr, false);
            var data = new WindowCompositionAttributeData {
                Attribute = 19, // WCA_ACCENT_POLICY
                Data = ptr,
                SizeOfData = size
            };
            return SetWindowCompositionAttribute(hwnd, ref data) != 0;
        } finally {
            Marshal.FreeHGlobal(ptr);
        }
    }

    public static bool ApplyNow(string title, string mode, int dark, int alphaOverride) {
        IntPtr hwnd = IntPtr.Zero;
        for (int attempt = 0; attempt < 12; ++attempt) {
            hwnd = FindWindowW(null, title);
            if (hwnd != IntPtr.Zero) break;
            Thread.Sleep(10);
        }
        if (hwnd == IntPtr.Zero) return false;

        int d = dark != 0 ? 1 : 0;
        DwmSetWindowAttribute(hwnd, 20, ref d, 4); // DWMWA_USE_IMMERSIVE_DARK_MODE

        const int GWL_STYLE = -16;
        const int WS_CAPTION = 0x00C00000;
        bool isFrameless = (GetWindowLong(hwnd, GWL_STYLE) & WS_CAPTION) == 0;

        if (mode == "none") {
            SetAccent(hwnd, 0, 0, 0);
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            if (!isFrameless) {
                MARGINS zero = new MARGINS { cxLeftWidth = 0, cxRightWidth = 0, cyTopHeight = 0, cyBottomHeight = 0 };
                DwmExtendFrameIntoClientArea(hwnd, ref zero);
            }
            return true;
        }

        uint r = dark != 0 ? 20u : 244u;
        uint g = dark != 0 ? 20u : 241u;
        uint b = dark != 0 ? 26u : 234u;
        if (mode == "blur") {
            r = dark != 0 ? 18u : 248u;
            g = dark != 0 ? 18u : 246u;
            b = dark != 0 ? 22u : 242u;
        } else if (mode == "mica_alt") {
            r = dark != 0 ? 30u : 235u;
            g = dark != 0 ? 26u : 231u;
            b = dark != 0 ? 38u : 242u;
        } else if (mode == "mica") {
            r = dark != 0 ? 24u : 242u;
            g = dark != 0 ? 24u : 239u;
            b = dark != 0 ? 30u : 236u;
        }

        uint defaultAlpha = (mode == "blur") ? 28u
            : (mode == "acrylic") ? (dark != 0 ? 115u : 92u)
            : (mode == "mica_alt") ? (dark != 0 ? 165u : 145u)
            : (dark != 0 ? 140u : 120u);
        uint alpha = alphaOverride >= 0 ? (uint)Math.Max(20, Math.Min(230, alphaOverride)) : defaultAlpha;
        uint abgr = (alpha << 24) | (b << 16) | (g << 8) | r;

        if (isFrameless) {
            int cornerPref = 2; // DWMWCP_ROUND so blur hugs rounded card edges cleanly
            DwmSetWindowAttribute(hwnd, 33, ref cornerPref, 4);
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            if (mode == "blur") {
                // Pure frosted blur-behind without heavy acrylic grain
                return SetAccent(hwnd, 3, 2, abgr); // ACCENT_ENABLE_BLURBEHIND
            }
            return SetAccent(hwnd, 4, 2, abgr); // ACCENT_ENABLE_ACRYLICBLURBEHIND (acrylic / mica / mica_alt)
        }

        MARGINS full = new MARGINS { cxLeftWidth = -1, cxRightWidth = -1, cyTopHeight = -1, cyBottomHeight = -1 };
        DwmExtendFrameIntoClientArea(hwnd, ref full);
        int corner = 2;
        DwmSetWindowAttribute(hwnd, 33, ref corner, 4);
        if (mode == "blur" || mode == "acrylic") {
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            return SetAccent(hwnd, 4, 2, abgr);
        }
        SetAccent(hwnd, 0, 0, 0);
        int backdropType = (mode == "mica_alt") ? 4 : 2;
        int hr = DwmSetWindowAttribute(hwnd, 38, ref backdropType, 4);
        if (hr != 0) return SetAccent(hwnd, 4, 2, abgr);
        return true;
    }
}
"@

$dir = Split-Path -Parent $CommandFile
$name = Split-Path -Leaf $CommandFile
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

$lastSeq = ""
$signal = New-Object System.Threading.AutoResetEvent($false)
$watcher = New-Object System.IO.FileSystemWatcher($dir, "bdq_*.json")
$watcher.NotifyFilter = [System.IO.NotifyFilters]::LastWrite -bor [System.IO.NotifyFilters]::FileName -bor [System.IO.NotifyFilters]::Size
$onChange = { $signal.Set() | Out-Null }
Register-ObjectEvent -InputObject $watcher -EventName Changed -Action $onChange | Out-Null
Register-ObjectEvent -InputObject $watcher -EventName Created -Action $onChange | Out-Null
$watcher.EnableRaisingEvents = $true

# Also watch legacy single command file for backwards compatibility
$legacyWatcher = New-Object System.IO.FileSystemWatcher($dir, $name)
$legacyWatcher.NotifyFilter = [System.IO.NotifyFilters]::LastWrite -bor [System.IO.NotifyFilters]::FileName -bor [System.IO.NotifyFilters]::Size
Register-ObjectEvent -InputObject $legacyWatcher -EventName Changed -Action $onChange | Out-Null
Register-ObjectEvent -InputObject $legacyWatcher -EventName Created -Action $onChange | Out-Null
$legacyWatcher.EnableRaisingEvents = $true

function Process-CmdFile {
    param([string]$FilePath, [bool]$DeleteAfter)
    $raw = ""
    for ($t = 0; $t -lt 4; ++$t) {
        try { $raw = [System.IO.File]::ReadAllText($FilePath); break } catch { Start-Sleep -Milliseconds 6 }
    }
    if ($DeleteAfter) {
        try { [System.IO.File]::Delete($FilePath) } catch {}
    }
    if (-not $raw) { return }
    try {
        $cmd = $raw | ConvertFrom-Json
        $seq = [string]$cmd.seq
        if (-not $DeleteAfter -and $seq -and $seq -eq $script:lastSeq) { return }
        if ($seq) { $script:lastSeq = $seq }
        if ($cmd.action -eq "sound") {
            $wav = [string]$cmd.wav
            $okS = [YbBackdropDaemon]::PlayWav($wav)
            Write-Output ("{""seq"":""" + $seq + """,""played"":" + ($okS.ToString().ToLower()) + "}")
            [Console]::Out.Flush()
        } else {
            $title = [string]$cmd.title
            $mode = [string]$cmd.mode
            $dark = [int]$cmd.dark
            $alpha = [int]$cmd.alpha
            if ($title) {
                $ok = [YbBackdropDaemon]::ApplyNow($title, $mode, $dark, $alpha)
                Write-Output ("{""seq"":""" + $seq + """,""applied"":" + ($ok.ToString().ToLower()) + "}")
                [Console]::Out.Flush()
            }
        }
    } catch {}
}

Write-Output '{"ready":true}'
[Console]::Out.Flush()

$lastFullscreen = $null

try {
    while ($true) {
        $fsNow = [YbBackdropDaemon]::IsFullscreen()
        if ($null -eq $lastFullscreen -or $fsNow -ne $lastFullscreen) {
            $lastFullscreen = $fsNow
            Write-Output ("{""fullscreen"":" + ($fsNow.ToString().ToLower()) + "}")
            [Console]::Out.Flush()
        }
        # Drain all queued bdq_*.json files in FIFO order so simultaneous multi-monitor toasts + sounds NEVER overwrite each other!
        $queued = @(Get-ChildItem -LiteralPath $dir -Filter "bdq_*.json" -File -ErrorAction SilentlyContinue | Sort-Object Name)
        foreach ($qf in $queued) {
            Process-CmdFile -FilePath $qf.FullName -DeleteAfter $true
        }
        if (Test-Path $CommandFile) {
            Process-CmdFile -FilePath $CommandFile -DeleteAfter $false
        }
        $signal.WaitOne(750) | Out-Null
    }
} finally {
    $watcher.EnableRaisingEvents = $false
    $watcher.Dispose()
    $legacyWatcher.EnableRaisingEvents = $false
    $legacyWatcher.Dispose()
    $signal.Dispose()
}
