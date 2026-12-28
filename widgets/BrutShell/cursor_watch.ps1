# Lightweight streaming global cursor position monitor for hover-opened hotzone drawers.
# Started ONLY while an unpinned drawer/dashboard is visible and killed immediately on close or pin.
$ErrorActionPreference = 'SilentlyContinue'

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class BrutCursorWatch {
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MONITORINFO {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [DllImport("user32.dll")]
    public static extern bool SetProcessDpiAwarenessContext(IntPtr value);

    [DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

    [DllImport("user32.dll")]
    public static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("shcore.dll")]
    public static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

    public static string Sample() {
        POINT pt;
        if (!GetCursorPos(out pt)) return "";
        double dpr = 1.0;
        int ox = 0, oy = 0;
        try {
            IntPtr mon = MonitorFromPoint(pt, 2);
            if (mon != IntPtr.Zero) {
                MONITORINFO mi = new MONITORINFO();
                mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
                if (GetMonitorInfo(mon, ref mi)) {
                    ox = mi.rcMonitor.Left;
                    oy = mi.rcMonitor.Top;
                }
                uint dx = 96, dy = 96;
                if (GetDpiForMonitor(mon, 0, out dx, out dy) == 0 && dx > 0) {
                    dpr = dx / 96.0;
                }
            }
        } catch {}
        int lx = ox + (int)Math.Round((pt.X - ox) / dpr);
        int ly = oy + (int)Math.Round((pt.Y - oy) / dpr);
        return lx + " " + ly;
    }
}
"@ -ErrorAction SilentlyContinue

try { [BrutCursorWatch]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null } catch {}

# Auto-stop after 45 seconds as a safety net if the parent ever fails to kill us.
$deadline = [DateTime]::UtcNow.AddSeconds(45)
while ([DateTime]::UtcNow -lt $deadline) {
    $sample = [BrutCursorWatch]::Sample()
    if ($sample) {
        [Console]::Out.WriteLine($sample)
        [Console]::Out.Flush()
    }
    Start-Sleep -Milliseconds 80
}
