using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using Microsoft.Win32;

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

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool SendNotifyMessageW(IntPtr hwnd, uint msg, UIntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SendMessageTimeoutW(IntPtr hwnd, uint msg, UIntPtr wParam, string lParam, uint flags, uint timeout, out UIntPtr res);

    [StructLayout(LayoutKind.Sequential)]
    private struct DwmColorizationParams {
        public uint ColorizationColor;
        public uint ColorizationAfterglow;
        public uint ColorizationColorBalance;
        public uint ColorizationAfterglowBalance;
        public uint ColorizationBlurBalance;
        public uint ColorizationGlassReflectionIntensity;
        public uint ColorizationOpaqueBlend;
    }

    [DllImport("dwmapi.dll", EntryPoint = "#127", PreserveSig = false)]
    private static extern void DwmGetColorizationParameters(ref DwmColorizationParams parameters);

    [DllImport("dwmapi.dll", EntryPoint = "#131", PreserveSig = false)]
    private static extern void DwmSetColorizationParameters(ref DwmColorizationParams parameters, bool unknown);

    [StructLayout(LayoutKind.Sequential)]
    private struct GdiplusStartupInput {
        public uint GdiplusVersion;
        public IntPtr DebugEventCallback;
        public int SuppressBackgroundThread;
        public int SuppressExternalCodecs;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct GpRect { public int X, Y, Width, Height; }

    [StructLayout(LayoutKind.Sequential)]
    private struct GpBitmapData {
        public uint Width;
        public uint Height;
        public int Stride;
        public int PixelFormat;
        public IntPtr Scan0;
        public UIntPtr Reserved;
    }

    [DllImport("gdiplus.dll")]
    private static extern int GdiplusStartup(out IntPtr token, ref GdiplusStartupInput input, IntPtr output);

    [DllImport("gdiplus.dll", CharSet = CharSet.Unicode)]
    private static extern int GdipLoadImageFromFile(string filename, out IntPtr image);

    [DllImport("gdiplus.dll")]
    private static extern int GdipGetImageThumbnail(IntPtr image, uint thumbWidth, uint thumbHeight, out IntPtr thumbImage, IntPtr callback, IntPtr callbackData);

    [DllImport("gdiplus.dll")]
    private static extern int GdipBitmapLockBits(IntPtr bitmap, ref GpRect rect, uint flags, int format, out GpBitmapData lockedBitmapData);

    [DllImport("gdiplus.dll")]
    private static extern int GdipBitmapUnlockBits(IntPtr bitmap, ref GpBitmapData lockedBitmapData);

    [DllImport("gdiplus.dll")]
    private static extern int GdipDisposeImage(IntPtr image);

    private static int accentSyncGeneration;
    private static readonly object AccentSyncLock = new object();
    private static IntPtr accentGdipToken = IntPtr.Zero;

    private static bool EnsureGdiplusStarted() {
        if (accentGdipToken != IntPtr.Zero) return true;
        var input = new GdiplusStartupInput { GdiplusVersion = 1 };
        return GdiplusStartup(out accentGdipToken, ref input, IntPtr.Zero) == 0 && accentGdipToken != IntPtr.Zero;
    }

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

    private static void RgbToHsl(byte r, byte g, byte b, out double h, out double s, out double l) {
        double rf = r / 255.0, gf = g / 255.0, bf = b / 255.0;
        double max = Math.Max(rf, Math.Max(gf, bf));
        double min = Math.Min(rf, Math.Min(gf, bf));
        l = (max + min) * 0.5;
        double d = max - min;
        if (d < 1e-6) {
            h = 0.0;
            s = 0.0;
            return;
        }
        s = l > 0.5 ? d / (2.0 - max - min) : d / (max + min);
        if (max == rf) h = ((gf - bf) / d + (gf < bf ? 6.0 : 0.0)) / 6.0;
        else if (max == gf) h = ((bf - rf) / d + 2.0) / 6.0;
        else h = ((rf - gf) / d + 4.0) / 6.0;
    }

    private static double Hue2Rgb(double p, double q, double t) {
        if (t < 0.0) t += 1.0;
        if (t > 1.0) t -= 1.0;
        if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
        if (t < 0.5) return q;
        if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
        return p;
    }

    private static void HslToRgb(double h, double s, double l, out byte r, out byte g, out byte b) {
        double rf, gf, bf;
        if (s < 1e-6) {
            rf = gf = bf = l;
        } else {
            double q = l < 0.5 ? l * (1.0 + s) : l + s - l * s;
            double p = 2.0 * l - q;
            rf = Hue2Rgb(p, q, h + 1.0 / 3.0);
            gf = Hue2Rgb(p, q, h);
            bf = Hue2Rgb(p, q, h - 1.0 / 3.0);
        }
        r = (byte)Math.Max(0, Math.Min(255, (int)Math.Round(rf * 255.0)));
        g = (byte)Math.Max(0, Math.Min(255, (int)Math.Round(gf * 255.0)));
        b = (byte)Math.Max(0, Math.Min(255, (int)Math.Round(bf * 255.0)));
    }

    private static bool TryParseHexRgb(string hex, out byte r, out byte g, out byte b) {
        r = g = b = 0;
        if (string.IsNullOrEmpty(hex)) return false;
        string s = hex.Trim();
        if (s.StartsWith("#")) s = s.Substring(1);
        if (s.Length == 8) s = s.Substring(2);
        if (s.Length != 6) return false;
        try {
            r = Convert.ToByte(s.Substring(0, 2), 16);
            g = Convert.ToByte(s.Substring(2, 2), 16);
            b = Convert.ToByte(s.Substring(4, 2), 16);
            return true;
        } catch {
            return false;
        }
    }

    public static bool ExtractWallpaperAccentRgb(string imagePath, out byte r, out byte g, out byte b) {
        r = g = b = 0;
        if (string.IsNullOrEmpty(imagePath) || !File.Exists(imagePath)) return false;
        IntPtr img = IntPtr.Zero;
        IntPtr thumb = IntPtr.Zero;
        bool locked = false;
        var bmpData = new GpBitmapData();
        try {
            if (!EnsureGdiplusStarted()) return false;
            if (GdipLoadImageFromFile(imagePath, out img) != 0 || img == IntPtr.Zero) return false;
            if (GdipGetImageThumbnail(img, 48, 48, out thumb, IntPtr.Zero, IntPtr.Zero) != 0 || thumb == IntPtr.Zero) return false;

            var rect = new GpRect { X = 0, Y = 0, Width = 48, Height = 48 };
            const uint ImageLockModeRead = 1u;
            const int PixelFormat32bppARGB = 0x26200A;
            if (GdipBitmapLockBits(thumb, ref rect, ImageLockModeRead, PixelFormat32bppARGB, out bmpData) != 0 || bmpData.Scan0 == IntPtr.Zero)
                return false;
            locked = true;

            int stride = bmpData.Stride;
            int absStride = Math.Abs(stride);
            int width = Math.Min(48, (int)bmpData.Width);
            int height = Math.Min(48, (int)bmpData.Height);
            if (width <= 0 || height <= 0 || absStride < width * 4) return false;

            byte[] rowBuf = new byte[absStride];
            const int Bins = 36;
            double[] binW = new double[Bins];
            double[] binR = new double[Bins];
            double[] binG = new double[Bins];
            double[] binB = new double[Bins];
            double sumR = 0, sumG = 0, sumB = 0;
            int total = 0;

            for (int y = 0; y < height; ++y) {
                IntPtr rowPtr = new IntPtr(bmpData.Scan0.ToInt64() + (long)y * stride);
                Marshal.Copy(rowPtr, rowBuf, 0, absStride);
                for (int x = 0; x < width; ++x) {
                    int off = x * 4;
                    byte cb = rowBuf[off + 0];
                    byte cg = rowBuf[off + 1];
                    byte cr = rowBuf[off + 2];
                    sumR += cr; sumG += cg; sumB += cb; total++;
                    double rf = cr / 255.0, gf = cg / 255.0, bf = cb / 255.0;
                    double max = Math.Max(rf, Math.Max(gf, bf));
                    double min = Math.Min(rf, Math.Min(gf, bf));
                    double delta = max - min;
                    double sat = max > 1e-6 ? delta / max : 0.0;
                    double val = max;
                    if (sat < 0.14 || val < 0.10 || val > 0.96) continue;

                    double hue;
                    if (delta < 1e-6) hue = 0.0;
                    else if (max == rf) hue = ((gf - bf) / delta + (gf < bf ? 6.0 : 0.0)) / 6.0;
                    else if (max == gf) hue = ((bf - rf) / delta + 2.0) / 6.0;
                    else hue = ((rf - gf) / delta + 4.0) / 6.0;

                    int bin = ((int)Math.Floor(hue * Bins)) % Bins;
                    if (bin < 0) bin += Bins;
                    double weight = sat * sat * Math.Max(0.15, 1.0 - Math.Abs(val - 0.55));
                    binW[bin] += weight;
                    binR[bin] += cr * weight;
                    binG[bin] += cg * weight;
                    binB[bin] += cb * weight;
                }
            }

            int bestBin = -1;
            double bestScore = 0.0;
            for (int i = 0; i < Bins; ++i) {
                int prev = (i + Bins - 1) % Bins;
                int next = (i + 1) % Bins;
                double score = binW[i] + 0.5 * (binW[prev] + binW[next]);
                if (score > bestScore) {
                    bestScore = score;
                    bestBin = i;
                }
            }

            if (bestBin >= 0 && binW[bestBin] > 0.5) {
                int prev = (bestBin + Bins - 1) % Bins;
                int next = (bestBin + 1) % Bins;
                double w = binW[bestBin] + 0.5 * (binW[prev] + binW[next]);
                double ar = (binR[bestBin] + 0.5 * (binR[prev] + binR[next])) / w;
                double ag = (binG[bestBin] + 0.5 * (binG[prev] + binG[next])) / w;
                double ab = (binB[bestBin] + 0.5 * (binB[prev] + binB[next])) / w;
                double h, s, l;
                RgbToHsl((byte)Math.Round(ar), (byte)Math.Round(ag), (byte)Math.Round(ab), out h, out s, out l);
                s = Math.Max(0.42, Math.Min(0.78, s));
                l = Math.Max(0.42, Math.Min(0.56, l));
                HslToRgb(h, s, l, out r, out g, out b);
                return true;
            }

            if (total > 0) {
                double h, s, l;
                RgbToHsl((byte)Math.Round(sumR / total), (byte)Math.Round(sumG / total), (byte)Math.Round(sumB / total), out h, out s, out l);
                l = Math.Max(0.38, Math.Min(0.54, l));
                HslToRgb(h, Math.Min(0.35, s), l, out r, out g, out b);
                return true;
            }
        } catch {} finally {
            if (locked && thumb != IntPtr.Zero) GdipBitmapUnlockBits(thumb, ref bmpData);
            if (thumb != IntPtr.Zero) GdipDisposeImage(thumb);
            if (img != IntPtr.Zero) GdipDisposeImage(img);
        }
        return false;
    }

    // Updates Windows 10/11 system Accent Color directly (DWM + Explorer\Accent + ImmersiveColorSet)
    // without touching the native Windows desktop wallpaper, avoiding all desktop/WorkerW flicker.
    private static bool SyncWindowsAccentNow(string imagePath, string hexColor, int generation) {
        if (Volatile.Read(ref accentSyncGeneration) != generation) return false;

        byte r, g, b;
        if (!TryParseHexRgb(hexColor, out r, out g, out b)) {
            if (!ExtractWallpaperAccentRgb(imagePath, out r, out g, out b)) return false;
        }

        // Decoding may finish after the user has selected another image.
        if (Volatile.Read(ref accentSyncGeneration) != generation) return false;

        uint accentAbgr = 0xFF000000u | ((uint)b << 16) | ((uint)g << 8) | r;
        uint rgb24 = ((uint)r << 16) | ((uint)g << 8) | b;

        // Skip registry writes and Windows' heavy ImmersiveColorSet broadcast when the accent already matches.
        try {
            using (var accRead = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Explorer\Accent", false))
            using (var dwmRead = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\DWM", false)) {
                object curMenu = accRead != null ? accRead.GetValue("AccentColorMenu") : null;
                object curDwm = dwmRead != null ? dwmRead.GetValue("AccentColor") : null;
                object curCol = dwmRead != null ? dwmRead.GetValue("ColorizationColor") : null;
                if (curMenu is int && curDwm is int && curCol is int) {
                    uint curMenuU = unchecked((uint)(int)curMenu);
                    uint curDwmU = unchecked((uint)(int)curDwm);
                    uint curColRgb = unchecked((uint)(int)curCol) & 0x00FFFFFFu;
                    if (curMenuU == accentAbgr && curDwmU == accentAbgr && curColRgb == rgb24) {
                        return true;
                    }
                }
            }
        } catch {}

        double h, s, l;
        RgbToHsl(r, g, b, out h, out s, out l);

        // Windows 11 8-slot AccentPalette: Light3, Light2, Light1, Accent, Dark1, Dark2, Dark3, System
        double[] lumSteps = new double[] {
            l + (1.0 - l) * 0.72,
            l + (1.0 - l) * 0.48,
            l + (1.0 - l) * 0.22,
            l,
            l * 0.84,
            l * 0.64,
            l * 0.42
        };
        double[] satScale = new double[] { 0.85, 0.90, 0.95, 1.0, 1.0, 0.96, 0.92 };

        byte[] palette = new byte[32];
        for (int i = 0; i < 7; ++i) {
            byte sr, sg, sb;
            if (i == 3) { sr = r; sg = g; sb = b; }
            else HslToRgb(h, Math.Max(0.0, Math.Min(1.0, s * satScale[i])), lumSteps[i], out sr, out sg, out sb);
            palette[i * 4 + 0] = sr;
            palette[i * 4 + 1] = sg;
            palette[i * 4 + 2] = sb;
            palette[i * 4 + 3] = 0x00;
        }

        uint dark1Abgr = 0xFF000000u | ((uint)palette[4 * 4 + 2] << 16) | ((uint)palette[4 * 4 + 1] << 8) | palette[4 * 4 + 0];
        uint colorizationAlpha = 0xC4000000u;

        try {
            using (var accKey = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Explorer\Accent")) {
                if (accKey != null) {
                    byte[] prev = accKey.GetValue("AccentPalette") as byte[];
                    if (prev != null && prev.Length >= 32) {
                        Array.Copy(prev, 28, palette, 28, 4);
                    } else {
                        palette[28] = 0x88; palette[29] = 0x17; palette[30] = 0x98; palette[31] = 0x00;
                    }
                    accKey.SetValue("AccentPalette", palette, RegistryValueKind.Binary);
                    accKey.SetValue("AccentColorMenu", unchecked((int)accentAbgr), RegistryValueKind.DWord);
                    accKey.SetValue("StartColorMenu", unchecked((int)dark1Abgr), RegistryValueKind.DWord);
                }
            }
            using (var dwmKey = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\DWM")) {
                if (dwmKey != null) {
                    object prevCol = dwmKey.GetValue("ColorizationColor");
                    if (prevCol is int) colorizationAlpha = unchecked((uint)(int)prevCol) & 0xFF000000u;
                    uint colValue = colorizationAlpha | rgb24;
                    dwmKey.SetValue("AccentColor", unchecked((int)accentAbgr), RegistryValueKind.DWord);
                    dwmKey.SetValue("ColorizationColor", unchecked((int)colValue), RegistryValueKind.DWord);
                    dwmKey.SetValue("ColorizationAfterglow", unchecked((int)colValue), RegistryValueKind.DWord);
                }
            }
        } catch {
            return false;
        }

        if (Volatile.Read(ref accentSyncGeneration) != generation) return false;

        uint broadcastArgb = colorizationAlpha | rgb24;
        bool dwmNotified = false;
        try {
            var p = new DwmColorizationParams();
            DwmGetColorizationParameters(ref p);
            p.ColorizationColor = (p.ColorizationColor & 0xFF000000u) | rgb24;
            p.ColorizationAfterglow = (p.ColorizationAfterglow & 0xFF000000u) | rgb24;
            broadcastArgb = p.ColorizationColor;
            DwmSetColorizationParameters(ref p, false);
            dwmNotified = true;
        } catch {}

        if (Volatile.Read(ref accentSyncGeneration) != generation) return false;

        try {
            IntPtr HWND_BROADCAST = new IntPtr(0xFFFF);
            // DwmSetColorizationParameters already notifies DWM and broadcasts WM_DWMCOLORIZATIONCOLORCHANGED.
            if (!dwmNotified) {
                SendNotifyMessageW(HWND_BROADCAST, 0x0320 /* WM_DWMCOLORIZATIONCOLORCHANGED */, new UIntPtr(broadcastArgb), new IntPtr(1));
            }
            UIntPtr res;
            SendMessageTimeoutW(HWND_BROADCAST, 0x001A /* WM_SETTINGCHANGE */, UIntPtr.Zero, "ImmersiveColorSet", 0x0002 /* SMTO_ABORTIFHUNG */, 150, out res);
        } catch {}
        return true;
    }

    public static void SyncWindowsAccentAsync(string imagePath, string hexColor) {
        int gen = Interlocked.Increment(ref accentSyncGeneration);
        ThreadPool.QueueUserWorkItem(delegate(object state) {
            lock (AccentSyncLock) {
                if (Volatile.Read(ref accentSyncGeneration) != gen) return;
                SyncWindowsAccentNow(imagePath, hexColor, gen);
            }
        });
    }
}
