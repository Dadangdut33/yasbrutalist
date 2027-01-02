using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// DWM window backdrop materials (Blur/Acrylic/Mica/Mica Alt), rounded region masking,
// and per-monitor fullscreen visibility scanning.
public static partial class YbShellDaemon {
    [StructLayout(LayoutKind.Sequential)]
    public struct MARGINS { public int cxLeftWidth, cxRightWidth, cyTopHeight, cyBottomHeight; }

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

    [DllImport("user32.dll")]
    public static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WindowCompositionAttributeData data);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
    public static extern int GetWindowLong(IntPtr hwnd, int index);

    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int val, int size);

    [DllImport("dwmapi.dll")]
    public static extern int DwmExtendFrameIntoClientArea(IntPtr hwnd, ref MARGINS margins);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);

    [DllImport("user32.dll")]
    public static extern uint GetDpiForWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern int SetWindowRgn(IntPtr hwnd, IntPtr hRgn, bool bRedraw);

    [DllImport("gdi32.dll")]
    public static extern IntPtr CreateRoundRectRgn(int x1, int y1, int x2, int y2, int cx, int cy);

    [DllImport("gdi32.dll")]
    public static extern IntPtr CreateRectRgn(int x1, int y1, int x2, int y2);

    [DllImport("gdi32.dll")]
    public static extern int CombineRgn(IntPtr hrgnDest, IntPtr hrgnSrc1, IntPtr hrgnSrc2, int fnCombineMode);

    [DllImport("gdi32.dll")]
    public static extern bool DeleteObject(IntPtr hObject);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern bool GetMonitorInfoW(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassNameW(IntPtr hwnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(WindowVisitor callback, IntPtr data);

    [DllImport("user32.dll")]
    private static extern bool GetClientRect(IntPtr hwnd, out RECT rect);

    [DllImport("user32.dll")]
    private static extern int MapWindowPoints(IntPtr from, IntPtr to, ref RECT rect, int count);

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out int value, int size);

    [DllImport("user32.dll")]
    private static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

    [DllImport("user32.dll")]
    private static extern int GetSystemMetrics(int index);

    // Skip shell overlays before deciding whether a monitor is covered. A
    // fullscreen game underneath Clipboard+ still counts when the overlay has focus.
    public static bool IsShellOverlay(string title) {
        return title == "YasbBar" || title.StartsWith("Yasbrutalist") ||
            title == "Quick Control" || title == "Screen time reminder" ||
            title == "Clipboard+ Workspace" || title.StartsWith("Desktop widget") ||
            title.StartsWith("Desktop controls") || title.StartsWith("Desktop grid") ||
            title == "Frame corner";
    }

    // Capture tools put a focusable selection surface over the desktop.
    // Look through it, preserving any fullscreen app underneath on that monitor.
    public static bool IsCaptureOverlay(string exePath) {
        switch (Path.GetFileName(exePath).ToLowerInvariant()) {
            case "screenclippinghost.exe":
            case "snippingtool.exe":
            case "snippingtoolhost.exe":
            case "screensketch.exe":
            case "sharex.exe":
                return true;
            default:
                return false;
        }
    }

    // YASB itself hosts bars, overlays, and its native fullscreen wallpaper
    // transition surface — never treat YASB's own windows as a fullscreen app.
    public static bool IsOwnShellExe(string exePath) {
        return Path.GetFileName(exePath).Equals("yasb.exe", StringComparison.OrdinalIgnoreCase);
    }

    // Shell fullscreen notifications can be missed during focus changes and
    // do not identify a monitor. Walk visible applications in stacking order.
    // Qt uses native monitor origins even on mixed-DPI Windows desktops.
    public static string CoveredScreens() {
        IntPtr oldDpi = SetThreadDpiAwarenessContext(new IntPtr(-4));
        try {
            int count = GetSystemMetrics(80); // SM_CMONITORS
            var decided = new HashSet<IntPtr>();
            var covered = new List<string>();
            IntPtr foreground = GetForegroundWindow();
            var name = new StringBuilder(256);
            EnumWindows(delegate(IntPtr hwnd, IntPtr unused) {
                if (!IsWindowVisible(hwnd) || IsIconic(hwnd)) return true;
                IntPtr monitor = MonitorFromWindow(hwnd, 0);
                if (monitor == IntPtr.Zero || decided.Contains(monitor)) return true;
                RECT client;
                if (!GetClientRect(hwnd, out client) || client.Right < 100 || client.Bottom < 100) return true;
                GetClassNameW(hwnd, name, name.Capacity);
                string cls = name.ToString();
                if (cls == "Progman" || cls == "WorkerW" || cls == "Shell_TrayWnd" ||
                    cls == "Shell_SecondaryTrayWnd" || cls == "NotifyIconOverflowWindow" ||
                    cls == "Windows.UI.Core.CoreWindow" || cls == "XamlExplorerHostIslandWindow") return true;
                int ex = GetWindowLong(hwnd, -20);
                if ((ex & 0x08000020) != 0 && hwnd != foreground) return true; // no-activate or transparent overlay
                int cloaked;
                if (DwmGetWindowAttribute(hwnd, 14, out cloaked, 4) == 0 && cloaked != 0) return true;
                GetWindowTextW(hwnd, name, name.Capacity);
                if (IsShellOverlay(name.ToString())) return true;
                var info = new MONITORINFO { cbSize = Marshal.SizeOf(typeof(MONITORINFO)) };
                if (!GetMonitorInfoW(monitor, ref info)) return true;
                RECT r = info.rcMonitor;
                MapWindowPoints(hwnd, IntPtr.Zero, ref client, 2);
                // The outer bounds of an ordinary maximized window include a
                // resize border. Only the actual client area counts here.
                bool full = client.Left <= r.Left + 2 && client.Top <= r.Top + 2 &&
                    client.Right >= r.Right - 2 && client.Bottom >= r.Bottom - 2;
                if (full) {
                    uint pid;
                    GetWindowThreadProcessId(hwnd, out pid);
                    string exe = ResolveExePath(pid);
                    if (IsCaptureOverlay(exe) || IsOwnShellExe(exe)) return true;
                    covered.Add("[" + r.Left + "," + r.Top + "]");
                }
                if (full || hwnd == foreground || (ex & 0x88) == 0) decided.Add(monitor);
                return decided.Count < count;
            }, IntPtr.Zero);
            covered.Sort();
            return "[" + string.Join(",", covered) + "]";
        } finally {
            if (oldDpi != IntPtr.Zero) SetThreadDpiAwarenessContext(oldDpi);
        }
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

    private static void ApplyCornerRegion(IntPtr hwnd, int tl, int tr, int br, int bl, int boxW, int boxH) {
        int maxR = Math.Max(Math.Max(tl, tr), Math.Max(br, bl));
        if (maxR <= 0 && boxW <= 0 && boxH <= 0) {
            SetWindowRgn(hwnd, IntPtr.Zero, true);
            return;
        }
        RECT wr;
        if (!GetWindowRect(hwnd, out wr)) return;
        double scale = 1.0;
        try { uint dpi = GetDpiForWindow(hwnd); if (dpi >= 72) scale = dpi / 96.0; } catch {}
        int pw = boxW > 0 ? Math.Min(wr.Right - wr.Left, (int)Math.Round(boxW * scale)) : (wr.Right - wr.Left);
        int ph = boxH > 0 ? Math.Min(wr.Bottom - wr.Top, (int)Math.Round(boxH * scale)) : (wr.Bottom - wr.Top);
        if (pw < 8 || ph < 8) return;
        int r = Math.Min((int)Math.Round(maxR * scale), Math.Min(pw, ph) / 2);
        if (r <= 0) {
            IntPtr rectRgn = CreateRectRgn(0, 0, pw, ph);
            if (rectRgn != IntPtr.Zero) SetWindowRgn(hwnd, rectRgn, true);
            return;
        }
        IntPtr rgn = CreateRoundRectRgn(0, 0, pw + 1, ph + 1, r * 2 + 1, r * 2 + 1);
        if (rgn == IntPtr.Zero) return;
        int[,] sq = new int[,] {
            { tl == 0 ? 1 : 0, 0, 0, r, r },
            { tr == 0 ? 1 : 0, pw - r, 0, pw, r },
            { br == 0 ? 1 : 0, pw - r, ph - r, pw, ph },
            { bl == 0 ? 1 : 0, 0, ph - r, r, ph }
        };
        for (int i = 0; i < 4; ++i) {
            if (sq[i, 0] == 0) continue;
            IntPtr patch = CreateRectRgn(sq[i, 1], sq[i, 2], sq[i, 3], sq[i, 4]);
            if (patch != IntPtr.Zero) {
                CombineRgn(rgn, rgn, patch, 2); // RGN_OR
                DeleteObject(patch);
            }
        }
        SetWindowRgn(hwnd, rgn, true);
    }

    public static bool ApplyNow(string title, string mode, int dark, int alphaOverride, bool squareCorners, int tl, int tr, int br, int bl, int boxW, int boxH) {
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
            if (isFrameless) {
                SetWindowRgn(hwnd, IntPtr.Zero, true);
            } else {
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

        uint defaultAlpha = (mode == "blur") ? 10u
            : (mode == "acrylic") ? (dark != 0 ? 72u : 56u)
            : (mode == "mica_alt") ? (dark != 0 ? 118u : 96u)
            : (dark != 0 ? 96u : 78u);
        uint alpha = alphaOverride >= 0 ? (uint)Math.Max(1, Math.Min(230, alphaOverride)) : defaultAlpha;
        uint abgr = (alpha << 24) | (b << 16) | (g << 8) | r;

        if (isFrameless) {
            bool customCorners = tl >= 0 && tr >= 0 && br >= 0 && bl >= 0;
            int cornerPref = (squareCorners || customCorners) ? 1 : 2;
            DwmSetWindowAttribute(hwnd, 33, ref cornerPref, 4);
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            // Windows 11 22H2+ renders ACCENT_ENABLE_BLURBEHIND (3) as solid black on frameless Qt WS_POPUP windows.
            // Use ACCENT_ENABLE_ACRYLICBLURBEHIND (4) for all frameless blur/acrylic/mica modes with mode-tuned tint alpha.
            bool ok = SetAccent(hwnd, 4, 2, abgr);
            if (customCorners) ApplyCornerRegion(hwnd, tl, tr, br, bl, boxW, boxH);
            else SetWindowRgn(hwnd, IntPtr.Zero, true);
            return ok;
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
