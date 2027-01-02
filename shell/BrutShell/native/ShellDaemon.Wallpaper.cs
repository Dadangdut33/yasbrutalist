using System;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// Desktop wallpaper layer management for Shell Layer mode:
// Parents frameless Qt wallpaper windows directly behind desktop icons (SHELLDLL_DefView)
// on both Windows 11 24H2/26H2 RaisedDesktop (child of Progman) and Windows 10 / 11 <=23H2
// (child of sibling WorkerW), with automatic Explorer-restart re-attachment.
public static partial class YbShellDaemon {
    [StructLayout(LayoutKind.Sequential)]
    private struct WPPOINT { public int X, Y; }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowExW(IntPtr parent, IntPtr childAfter, string cls, string title);

    [DllImport("user32.dll")]
    private static extern IntPtr SetParent(IntPtr child, IntPtr newParent);

    [DllImport("user32.dll")]
    private static extern IntPtr GetAncestor(IntPtr hwnd, uint gaFlags);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongW")]
    private static extern int SetWindowLong(IntPtr hwnd, int index, int newLong);

    [DllImport("user32.dll")]
    private static extern bool SetLayeredWindowAttributes(IntPtr hwnd, uint crKey, byte bAlpha, uint dwFlags);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hwnd, IntPtr insertAfter, int x, int y, int cx, int cy, uint flags);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromPoint(WPPOINT pt, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool SystemParametersInfoW(uint uiAction, uint uiParam, StringBuilder pvParam, uint fWinIni);

    private class WallpaperLayerEntry {
        public string Title;
        public int X, Y, W, H;
    }

    private static readonly Dictionary<string, WallpaperLayerEntry> attachedWallpapers =
        new Dictionary<string, WallpaperLayerEntry>(StringComparer.Ordinal);
    private static IntPtr lastDesktopHost = IntPtr.Zero;
    private static IntPtr lastProgman = IntPtr.Zero;

    // Resolve desktop wallpaper host across Windows 10, Windows 11 <=23H2, and Windows 11 24H2+/26H2.
    // Returns parent HWND to attach to, plus insertAfter HWND (SHELLDLL_DefView on 24H2+ RaisedDesktop,
    // or IntPtr.Zero on legacy sibling WorkerW).
    private static bool ResolveDesktopWallpaperHost(out IntPtr hostParent, out IntPtr insertAfter, out bool isRaisedDesktop) {
        hostParent = IntPtr.Zero;
        insertAfter = IntPtr.Zero;
        isRaisedDesktop = false;

        IntPtr progman = FindWindowW("Progman", null);
        if (progman == IntPtr.Zero) return false;

        UIntPtr res;
        SendMessageTimeoutW(progman, 0x052C, new UIntPtr(0xD), new IntPtr(0x1), 0x0000, 1000, out res);

        IntPtr progmanDefView = FindWindowExW(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
        IntPtr progmanWorker = FindWindowExW(progman, IntPtr.Zero, "WorkerW", null);

        // Windows 11 24H2+ RaisedDesktop: SHELLDLL_DefView (WS_EX_LAYERED) and WorkerW are both children of Progman.
        if (progmanDefView != IntPtr.Zero && progmanWorker != IntPtr.Zero) {
            hostParent = progman;
            insertAfter = progmanDefView;
            isRaisedDesktop = true;
            lastProgman = progman;
            lastDesktopHost = progman;
            return true;
        }

        // Windows 10 / Windows 11 <=23H2: SHELLDLL_DefView sits inside a top-level WorkerW,
        // and the wallpaper WorkerW is the sibling directly behind it.
        IntPtr legacyWorker = IntPtr.Zero;
        EnumWindows(delegate(IntPtr top, IntPtr unused) {
            IntPtr dv = FindWindowExW(top, IntPtr.Zero, "SHELLDLL_DefView", null);
            if (dv != IntPtr.Zero) {
                legacyWorker = FindWindowExW(IntPtr.Zero, top, "WorkerW", null);
                return false;
            }
            return true;
        }, IntPtr.Zero);

        if (legacyWorker != IntPtr.Zero) {
            hostParent = legacyWorker;
            insertAfter = IntPtr.Zero;
            isRaisedDesktop = false;
            lastProgman = progman;
            lastDesktopHost = legacyWorker;
            return true;
        }

        // Fallback if WorkerW didn't spawn yet but Progman owns SHELLDLL_DefView directly.
        if (progmanDefView != IntPtr.Zero) {
            hostParent = progman;
            insertAfter = progmanDefView;
            isRaisedDesktop = true;
            lastProgman = progman;
            lastDesktopHost = progman;
            return true;
        }

        return false;
    }

    private static IntPtr FindWallpaperHwnd(string title) {
        IntPtr hwnd = FindWindowW(null, title);
        if (hwnd != IntPtr.Zero) return hwnd;
        if (lastDesktopHost != IntPtr.Zero && IsWindow(lastDesktopHost)) {
            hwnd = FindWindowExW(lastDesktopHost, IntPtr.Zero, null, title);
            if (hwnd != IntPtr.Zero) return hwnd;
        }
        IntPtr progman = FindWindowW("Progman", null);
        if (progman != IntPtr.Zero) {
            hwnd = FindWindowExW(progman, IntPtr.Zero, null, title);
            if (hwnd != IntPtr.Zero) return hwnd;
        }
        return IntPtr.Zero;
    }

    public static bool AttachWallpaperLayer(string title, int physX, int physY, int physW, int physH) {
        if (string.IsNullOrEmpty(title)) return false;
        attachedWallpapers[title] = new WallpaperLayerEntry { Title = title, X = physX, Y = physY, W = physW, H = physH };
        return AttachWallpaperNow(title, physX, physY, physW, physH, true);
    }

    private static bool AttachWallpaperNow(string title, int physX, int physY, int physW, int physH, bool retry) {
        IntPtr oldDpi = SetThreadDpiAwarenessContext(new IntPtr(-4));
        try {
            IntPtr hwnd = IntPtr.Zero;
            int tries = retry ? 15 : 1;
            for (int i = 0; i < tries; ++i) {
                hwnd = FindWallpaperHwnd(title);
                if (hwnd != IntPtr.Zero) break;
                Thread.Sleep(15);
            }
            if (hwnd == IntPtr.Zero) return false;

            IntPtr hostParent, insertAfter;
            bool isRaised;
            if (!ResolveDesktopWallpaperHost(out hostParent, out insertAfter, out isRaised)) return false;

            // Snap to exact native physical monitor bounds so mixed/fractional DPI has zero 1px gaps.
            int rx = physX, ry = physY, rw = Math.Max(1, physW), rh = Math.Max(1, physH);
            IntPtr mon = MonitorFromPoint(new WPPOINT { X = rx + rw / 2, Y = ry + rh / 2 }, 2 /* MONITOR_DEFAULTTONEAREST */);
            if (mon != IntPtr.Zero) {
                var mi = new MONITORINFO { cbSize = Marshal.SizeOf(typeof(MONITORINFO)) };
                if (GetMonitorInfoW(mon, ref mi)) {
                    rx = mi.rcMonitor.Left;
                    ry = mi.rcMonitor.Top;
                    rw = Math.Max(1, mi.rcMonitor.Right - mi.rcMonitor.Left);
                    rh = Math.Max(1, mi.rcMonitor.Bottom - mi.rcMonitor.Top);
                }
            }

            RECT hostRect;
            if (!GetWindowRect(hostParent, out hostRect)) return false;

            const int GWL_STYLE = -16;
            const int GWL_EXSTYLE = -20;
            const uint WS_CHILD = 0x40000000u;
            const uint WS_POPUP = 0x80000000u;
            const uint WS_EX_LAYERED = 0x00080000u;
            const uint WS_EX_TRANSPARENT = 0x00000020u;
            const uint WS_EX_NOACTIVATE = 0x08000000u;
            const uint WS_EX_TOOLWINDOW = 0x00000080u;

            uint style = unchecked((uint)GetWindowLong(hwnd, GWL_STYLE));
            SetWindowLong(hwnd, GWL_STYLE, unchecked((int)((style & ~WS_POPUP) | WS_CHILD)));

            uint ex = unchecked((uint)GetWindowLong(hwnd, GWL_EXSTYLE));
            uint nextEx = ex | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW;
            if (isRaised) nextEx |= WS_EX_LAYERED;
            SetWindowLong(hwnd, GWL_EXSTYLE, unchecked((int)nextEx));
            if (isRaised) SetLayeredWindowAttributes(hwnd, 0, 255, 2 /* LWA_ALPHA */);

            if (GetAncestor(hwnd, 1 /* GA_PARENT */) != hostParent) {
                SetParent(hwnd, hostParent);
            }

            int localX = rx - hostRect.Left;
            int localY = ry - hostRect.Top;
            uint swpFlags = 0x0010u /* SWP_NOACTIVATE */ | 0x0040u /* SWP_SHOWWINDOW */ | 0x0020u /* SWP_FRAMECHANGED */;
            if (insertAfter == IntPtr.Zero) swpFlags |= 0x0004u /* SWP_NOZORDER */;
            SetWindowPos(hwnd, insertAfter, localX, localY, rw, rh, swpFlags);
            return true;
        } finally {
            if (oldDpi != IntPtr.Zero) SetThreadDpiAwarenessContext(oldDpi);
        }
    }

    public static bool DetachWallpaperLayer(string title) {
        if (string.IsNullOrEmpty(title)) return false;
        attachedWallpapers.Remove(title);
        IntPtr hwnd = FindWallpaperHwnd(title);
        if (hwnd == IntPtr.Zero) return false;

        const int GWL_STYLE = -16;
        const uint WS_CHILD = 0x40000000u;
        const uint WS_POPUP = 0x80000000u;

        SetParent(hwnd, IntPtr.Zero);
        uint style = unchecked((uint)GetWindowLong(hwnd, GWL_STYLE));
        SetWindowLong(hwnd, GWL_STYLE, unchecked((int)((style & ~WS_CHILD) | WS_POPUP)));
        return true;
    }

    // Re-attach registered wallpaper layers automatically if explorer.exe restarts and replaces Progman.
    public static void EnsureWallpapersAttached() {
        if (attachedWallpapers.Count == 0) return;
        IntPtr currentProgman = FindWindowW("Progman", null);
        if (currentProgman == IntPtr.Zero) return;
        bool progmanChanged = currentProgman != lastProgman || !IsWindow(lastDesktopHost);
        if (!progmanChanged) {
            bool anyDetached = false;
            foreach (var kv in attachedWallpapers) {
                IntPtr h = FindWallpaperHwnd(kv.Key);
                if (h != IntPtr.Zero && GetAncestor(h, 1) != lastDesktopHost) {
                    anyDetached = true;
                    break;
                }
            }
            if (!anyDetached) return;
        }
        foreach (var kv in attachedWallpapers) {
            AttachWallpaperNow(kv.Key, kv.Value.X, kv.Value.Y, kv.Value.W, kv.Value.H, false);
        }
    }

    public static string GetSystemWallpaperPath() {
        var sb = new StringBuilder(520);
        if (SystemParametersInfoW(0x0073 /* SPI_GETDESKWALLPAPER */, (uint)sb.Capacity, sb, 0)) {
            return sb.ToString().Trim();
        }
        return "";
    }
}
