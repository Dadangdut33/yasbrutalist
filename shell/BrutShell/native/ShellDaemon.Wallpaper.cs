using System;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// Desktop wallpaper layer management for Shell Layer mode:
// Parents frameless Qt wallpaper windows directly behind desktop icons (SHELLDLL_DefView)
// and strictly ABOVE Explorer's WorkerW on both Windows 11 24H2/26H2 RaisedDesktop
// (children of Progman) and Windows 10 / 11 <=23H2 (child of sibling WorkerW), with
// automatic Z-order enforcement and Explorer-restart re-attachment.
public static partial class YbShellDaemon {
    [StructLayout(LayoutKind.Sequential)]
    private struct WPPOINT { public int X, Y; }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowExW(IntPtr parent, IntPtr childAfter, string cls, string title);

    [DllImport("user32.dll")]
    private static extern IntPtr SetParent(IntPtr child, IntPtr newParent);

    [DllImport("user32.dll")]
    private static extern IntPtr GetAncestor(IntPtr hwnd, uint gaFlags);

    [DllImport("user32.dll")]
    private static extern IntPtr GetWindow(IntPtr hwnd, uint cmd);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongW")]
    private static extern int SetWindowLong(IntPtr hwnd, int index, int newLong);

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
    private static IntPtr lastDefView = IntPtr.Zero;
    private static bool lastIsRaised = false;

    private static IntPtr FindLegacySiblingWorker() {
        IntPtr legacyWorker = IntPtr.Zero;
        EnumWindows(delegate(IntPtr top, IntPtr unused) {
            IntPtr dv = FindWindowExW(top, IntPtr.Zero, "SHELLDLL_DefView", null);
            if (dv != IntPtr.Zero) {
                legacyWorker = FindWindowExW(IntPtr.Zero, top, "WorkerW", null);
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return legacyWorker;
    }

    // Resolve desktop wallpaper host across Windows 10, Windows 11 <=23H2, and Windows 11 24H2+/26H2.
    // IMPORTANT: Never send 0x052C to Progman when the desktop WorkerW already exists — sending
    // 0x052C on Windows 11 24H2+/26H2 causes Explorer to raise WorkerW right below SHELLDLL_DefView,
    // which would push already-attached wallpaper windows behind Explorer's opaque WorkerW!
    private static bool ResolveDesktopWallpaperHost(out IntPtr hostParent, out IntPtr insertAfter, out bool isRaisedDesktop) {
        hostParent = IntPtr.Zero;
        insertAfter = IntPtr.Zero;
        isRaisedDesktop = false;

        IntPtr progman = FindWindowW("Progman", null);
        if (progman == IntPtr.Zero) return false;

        IntPtr progmanDefView = FindWindowExW(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
        IntPtr progmanWorker = FindWindowExW(progman, IntPtr.Zero, "WorkerW", null);

        // Windows 11 24H2+ RaisedDesktop: SHELLDLL_DefView and WorkerW are already children of Progman.
        if (progmanDefView != IntPtr.Zero && progmanWorker != IntPtr.Zero) {
            hostParent = progman;
            insertAfter = progmanDefView;
            isRaisedDesktop = true;
            lastProgman = progman;
            lastDesktopHost = progman;
            lastDefView = progmanDefView;
            lastIsRaised = true;
            return true;
        }

        // Windows 10 / 11 <=23H2: check if legacy sibling WorkerW already exists before sending 0x052C.
        IntPtr legacyWorker = FindLegacySiblingWorker();
        if (legacyWorker == IntPtr.Zero) {
            UIntPtr res;
            SendMessageTimeoutW(progman, 0x052C, new UIntPtr(0xD), new IntPtr(0x1), 0x0000, 1000, out res);
            progmanDefView = FindWindowExW(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
            progmanWorker = FindWindowExW(progman, IntPtr.Zero, "WorkerW", null);
            if (progmanDefView != IntPtr.Zero && progmanWorker != IntPtr.Zero) {
                hostParent = progman;
                insertAfter = progmanDefView;
                isRaisedDesktop = true;
                lastProgman = progman;
                lastDesktopHost = progman;
                lastDefView = progmanDefView;
                lastIsRaised = true;
                return true;
            }
            legacyWorker = FindLegacySiblingWorker();
        }

        if (legacyWorker != IntPtr.Zero) {
            hostParent = legacyWorker;
            insertAfter = IntPtr.Zero;
            isRaisedDesktop = false;
            lastProgman = progman;
            lastDesktopHost = legacyWorker;
            lastDefView = IntPtr.Zero;
            lastIsRaised = false;
            return true;
        }

        if (progmanDefView != IntPtr.Zero) {
            hostParent = progman;
            insertAfter = progmanDefView;
            isRaisedDesktop = true;
            lastProgman = progman;
            lastDesktopHost = progman;
            lastDefView = progmanDefView;
            lastIsRaised = true;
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
            const uint WS_EX_TRANSPARENT = 0x00000020u;
            const uint WS_EX_NOACTIVATE = 0x08000000u;
            const uint WS_EX_TOOLWINDOW = 0x00000080u;

            uint style = unchecked((uint)GetWindowLong(hwnd, GWL_STYLE));
            SetWindowLong(hwnd, GWL_STYLE, unchecked((int)((style & ~WS_POPUP) | WS_CHILD)));

            // Preserve Qt's native DirectComposition/DXGI flags (do not force SetLayeredWindowAttributes).
            uint ex = unchecked((uint)GetWindowLong(hwnd, GWL_EXSTYLE));
            uint nextEx = ex | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW;
            SetWindowLong(hwnd, GWL_EXSTYLE, unchecked((int)nextEx));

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

    // Returns true if Explorer's WorkerW is positioned ABOVE hwnd inside Progman (which hides hwnd).
    private static bool IsBehindWorkerW(IntPtr defView, IntPtr hwnd) {
        if (defView == IntPtr.Zero || hwnd == IntPtr.Zero) return false;
        var sb = new StringBuilder(64);
        IntPtr cur = GetWindow(defView, 2 /* GW_HWNDNEXT */);
        int guard = 0;
        while (cur != IntPtr.Zero && guard++ < 64) {
            if (cur == hwnd) return false; // Found our wallpaper BEFORE WorkerW -> visible!
            sb.Length = 0;
            GetClassNameW(cur, sb, sb.Capacity);
            if (sb.ToString() == "WorkerW") return true; // WorkerW is above our wallpaper -> hidden!
            cur = GetWindow(cur, 2 /* GW_HWNDNEXT */);
        }
        return true;
    }

    // Re-attach registered wallpaper layers automatically if explorer.exe restarts OR
    // if Explorer raises WorkerW above our windows (e.g. during silent Windows wallpaper sync).
    public static void EnsureWallpapersAttached() {
        if (attachedWallpapers.Count == 0) return;
        IntPtr currentProgman = FindWindowW("Progman", null);
        if (currentProgman == IntPtr.Zero) return;
        bool progmanChanged = currentProgman != lastProgman || !IsWindow(lastDesktopHost);
        if (progmanChanged) {
            foreach (var kv in attachedWallpapers) {
                AttachWallpaperNow(kv.Key, kv.Value.X, kv.Value.Y, kv.Value.W, kv.Value.H, false);
            }
            return;
        }
        IntPtr defView = lastIsRaised ? FindWindowExW(currentProgman, IntPtr.Zero, "SHELLDLL_DefView", null) : IntPtr.Zero;
        foreach (var kv in attachedWallpapers) {
            IntPtr h = FindWallpaperHwnd(kv.Key);
            if (h == IntPtr.Zero) continue;
            if (GetAncestor(h, 1) != lastDesktopHost) {
                AttachWallpaperNow(kv.Key, kv.Value.X, kv.Value.Y, kv.Value.W, kv.Value.H, false);
            } else if (lastIsRaised && defView != IntPtr.Zero && IsBehindWorkerW(defView, h)) {
                // Fast Z-order bump right behind SHELLDLL_DefView (above WorkerW) with zero flicker.
                SetWindowPos(h, defView, 0, 0, 0, 0, 0x0001u /* SWP_NOSIZE */ | 0x0002u /* SWP_NOMOVE */ | 0x0010u /* SWP_NOACTIVATE */ | 0x0040u /* SWP_SHOWWINDOW */);
            }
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
