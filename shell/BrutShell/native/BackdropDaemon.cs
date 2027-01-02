using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Diagnostics;
using System.Collections.Generic;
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

    [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
    public static extern bool PlaySoundW(string pszSound, IntPtr hmod, uint fdwSound);

    [DllImport("winmm.dll", EntryPoint = "PlaySoundW")]
    public static extern bool PlaySoundMem(IntPtr pszSound, IntPtr hmod, uint fdwSound);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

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

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextW(IntPtr hwnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern uint GetClipboardSequenceNumber();

    [DllImport("user32.dll")]
    static extern bool OpenClipboard(IntPtr hWndNewOwner);

    [DllImport("user32.dll")]
    static extern bool CloseClipboard();

    [DllImport("user32.dll")]
    static extern bool EmptyClipboard();

    [DllImport("user32.dll")]
    static extern IntPtr SetClipboardData(uint uFormat, IntPtr hMem);

    [DllImport("kernel32.dll")]
    static extern IntPtr GlobalAlloc(uint uFlags, UIntPtr dwBytes);

    [DllImport("kernel32.dll")]
    static extern IntPtr GlobalLock(IntPtr hMem);

    [DllImport("kernel32.dll")]
    static extern bool GlobalUnlock(IntPtr hMem);

    [DllImport("kernel32.dll")]
    static extern IntPtr GlobalFree(IntPtr hMem);

    [DllImport("user32.dll")]
    static extern short GetAsyncKeyState(int key);

    [DllImport("user32.dll")]
    static extern uint SendInput(uint count, INPUT[] input, int size);

    [StructLayout(LayoutKind.Sequential)]
    struct INPUT {
        public uint type;
        public Keyboard keyboard;
        public uint pad1, pad2;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct Keyboard {
        public ushort key, scan;
        public uint flags, time;
        public UIntPtr extra;
    }

    static INPUT Key(ushort key, bool up) {
        return new INPUT { type = 1, keyboard = new Keyboard { key = key, flags = up ? 2u : 0u } };
    }

    static bool SetClipboardUnicode(string text, out uint seq) {
        seq = GetClipboardSequenceNumber();
        bool opened = false;
        for (int i = 0; i < 8; i++) {
            if (OpenClipboard(IntPtr.Zero)) { opened = true; break; }
            Thread.Sleep(8);
        }
        if (!opened) return false;
        try {
            if (!EmptyClipboard()) return false;
            char[] chars = (text ?? "").ToCharArray();
            int byteCount = (chars.Length + 1) * 2;
            IntPtr hMem = GlobalAlloc(0x0002u, (UIntPtr)byteCount); // GMEM_MOVEABLE
            if (hMem == IntPtr.Zero) return false;
            IntPtr ptr = GlobalLock(hMem);
            if (ptr == IntPtr.Zero) { GlobalFree(hMem); return false; }
            try {
                Marshal.Copy(chars, 0, ptr, chars.Length);
                Marshal.WriteInt16(ptr, chars.Length * 2, 0);
            } finally {
                GlobalUnlock(hMem);
            }
            if (SetClipboardData(13u, hMem) == IntPtr.Zero) { // CF_UNICODETEXT
                GlobalFree(hMem);
                return false;
            }
        } finally {
            CloseClipboard();
        }
        // Closing publishes synthesized formats and can advance the sequence.
        seq = GetClipboardSequenceNumber();
        return true;
    }

    static bool PasteToTarget(long target, uint sequence, int delayMs) {
        if (target <= 0) return false;
        if (delayMs > 0) Thread.Sleep(Math.Min(1500, delayMs));
        var keys = new [] { Key(17, false), Key(86, false), Key(86, true), Key(17, true) };
        var titleBuf = new StringBuilder(64);
        for (int i = 0; i < 40; i++) {
            if (GetClipboardSequenceNumber() != sequence) return false;
            IntPtr fg = GetForegroundWindow();
            long fgId = fg.ToInt64();
            if (fgId == target) {
                if (GetAsyncKeyState(13) >= 0 && GetAsyncKeyState(16) >= 0 && GetAsyncKeyState(17) >= 0 && GetAsyncKeyState(18) >= 0 &&
                    GetAsyncKeyState(91) >= 0 && GetAsyncKeyState(92) >= 0 && GetAsyncKeyState(86) >= 0) {
                    return SendInput(4, keys, Marshal.SizeOf(typeof(INPUT))) == 4;
                }
            } else if (fgId != 0) {
                titleBuf.Length = 0;
                GetWindowTextW(fg, titleBuf, titleBuf.Capacity);
                if (titleBuf.ToString() != "Clipboard+ Workspace" && i >= 6) return false;
            }
            Thread.Sleep(15);
        }
        return false;
    }

    private static readonly Dictionary<string, IntPtr> _wavMem = new Dictionary<string, IntPtr>(StringComparer.OrdinalIgnoreCase);
    private static readonly List<GCHandle> _wavPins = new List<GCHandle>();
    private static long _lastTickMs = 0;

    public static void PreloadSounds(string soundsDir) {
        try {
            if (string.IsNullOrEmpty(soundsDir) || !Directory.Exists(soundsDir)) return;
            foreach (string wav in Directory.GetFiles(soundsDir, "*.wav")) {
                CacheWav(wav);
            }
        } catch {}
    }

    private static IntPtr CacheWav(string path) {
        string norm = Path.GetFullPath(path);
        IntPtr ptr;
        if (_wavMem.TryGetValue(norm, out ptr)) return ptr;
        if (!File.Exists(norm)) return IntPtr.Zero;
        byte[] data = File.ReadAllBytes(norm);
        if (data == null || data.Length < 44) return IntPtr.Zero;
        GCHandle handle = GCHandle.Alloc(data, GCHandleType.Pinned);
        _wavPins.Add(handle);
        ptr = handle.AddrOfPinnedObject();
        _wavMem[norm] = ptr;
        return ptr;
    }

    private delegate bool WindowVisitor(IntPtr hwnd, IntPtr data);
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
                    if (IsCaptureOverlay(ResolveExePath(pid))) return true;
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

    public static bool PlayWav(string path, bool noStop) {
        if (string.IsNullOrEmpty(path)) return false;
        try {
            long now = (Stopwatch.GetTimestamp() * 1000L) / Stopwatch.Frequency;
            // Tight 55 ms debounce for continuous volume/brightness ticks keeps rapid scrolling snappy
            // and immediate (zero 180 ms SND_NOSTOP lockouts or PowerShell runspace stalls).
            if (noStop && (now - _lastTickMs) < 55) return true;
            IntPtr ptr = CacheWav(path);
            if (ptr == IntPtr.Zero) return false;
            // SND_MEMORY (0x4) | SND_ASYNC (0x1) | SND_NODEFAULT (0x2)
            bool ok = PlaySoundMem(ptr, IntPtr.Zero, 0x00000007u);
            if (ok) _lastTickMs = now;
            return ok;
        } catch {
            return PlaySoundW(path, IntPtr.Zero, 0x00020003u);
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

    // Minimal zero-allocation flat JSON reader for daemon queue files (runs in microseconds, zero PowerShell overhead)
    private static int FindJsonValue(string json, string key) {
        string needle = "\"" + key + "\"";
        int idx = 0;
        while ((idx = json.IndexOf(needle, idx, StringComparison.Ordinal)) >= 0) {
            int pos = idx + needle.Length;
            while (pos < json.Length && char.IsWhiteSpace(json[pos])) pos++;
            if (pos < json.Length && json[pos] == ':') {
                pos++;
                while (pos < json.Length && char.IsWhiteSpace(json[pos])) pos++;
                return pos;
            }
            idx += needle.Length;
        }
        return -1;
    }

    private static string JsonString(string json, string key) {
        int pos = FindJsonValue(json, key);
        if (pos < 0 || pos >= json.Length || json[pos] != '"') return "";
        pos++;
        var sb = new StringBuilder();
        while (pos < json.Length) {
            char c = json[pos++];
            if (c == '"') break;
            if (c == '\\' && pos < json.Length) {
                char esc = json[pos++];
                if (esc == '"' || esc == '\\' || esc == '/') sb.Append(esc);
                else if (esc == 'n') sb.Append('\n');
                else if (esc == 'r') sb.Append('\r');
                else if (esc == 't') sb.Append('\t');
                else if (esc == 'u' && pos + 4 <= json.Length) {
                    int code;
                    if (int.TryParse(json.Substring(pos, 4), System.Globalization.NumberStyles.HexNumber, null, out code)) {
                        sb.Append((char)code);
                        pos += 4;
                    }
                } else sb.Append(esc);
            } else {
                sb.Append(c);
            }
        }
        return sb.ToString();
    }

    private static bool JsonBool(string json, string key) {
        int pos = FindJsonValue(json, key);
        if (pos < 0 || pos + 4 > json.Length) return false;
        return string.Compare(json, pos, "true", 0, 4, StringComparison.OrdinalIgnoreCase) == 0;
    }

    private static int JsonInt(string json, string key, int fallback) {
        int pos = FindJsonValue(json, key);
        if (pos < 0 || pos >= json.Length) return fallback;
        int start = pos;
        if (json[pos] == '-') pos++;
        while (pos < json.Length && char.IsDigit(json[pos])) pos++;
        int v;
        return int.TryParse(json.Substring(start, pos - start), out v) ? v : fallback;
    }

    private static long JsonLong(string json, string key, long fallback) {
        int pos = FindJsonValue(json, key);
        if (pos < 0 || pos >= json.Length) return fallback;
        int start = pos;
        if (json[pos] == '-') pos++;
        while (pos < json.Length && char.IsDigit(json[pos])) pos++;
        long v;
        return long.TryParse(json.Substring(start, pos - start), out v) ? v : fallback;
    }

    private static string ReadAllWithRetry(string path) {
        for (int i = 0; i < 6; ++i) {
            try {
                if (!File.Exists(path)) return "";
                using (var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                using (var sr = new StreamReader(fs, Encoding.UTF8)) {
                    return sr.ReadToEnd();
                }
            } catch {
                Thread.Sleep(3);
            }
        }
        return "";
    }

    // Only send elapsed idle time for the current unlocked interactive session.
    [StructLayout(LayoutKind.Sequential)]
    private struct LastInput { public uint size, tick; }
    [DllImport("user32.dll")]
    private static extern bool GetLastInputInfo(ref LastInput input);
    [DllImport("wtsapi32.dll")]
    private static extern bool WTSQuerySessionInformationW(IntPtr server, int session, int infoClass, out IntPtr data, out int bytes);
    [DllImport("wtsapi32.dll")]
    private static extern void WTSFreeMemory(IntPtr data);
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")]
    private static extern bool EnumChildWindows(IntPtr hwndParent, WindowVisitor callback, IntPtr lParam);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool QueryFullProcessImageNameW(IntPtr hProcess, uint flags, StringBuilder exeName, ref uint size);

    // Native Everything 1.4 & 1.5a IPC (WM_COPYDATA) — works directly with both default and 1.5a named instances
    [StructLayout(LayoutKind.Sequential)] private struct COPYDATASTRUCT { public IntPtr dwData; public int cbData; public IntPtr lpData; }
    [StructLayout(LayoutKind.Sequential)] private struct EV_WNDCLASSEX {
        public uint cbSize, style; public EvWndProc lpfnWndProc; public int cbClsExtra, cbWndExtra;
        public IntPtr hInstance, hIcon, hCursor, hbrBackground;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszMenuName;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszClassName;
        public IntPtr hIconSm;
    }
    private delegate IntPtr EvWndProc(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);
    [StructLayout(LayoutKind.Sequential)] private struct EV_MSG { public IntPtr hwnd; public uint message; public IntPtr wParam, lParam; public uint time; public int x, y; }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr SendMessageTimeoutW(IntPtr h, uint msg, UIntPtr w, IntPtr l, uint flags, uint timeout, out UIntPtr res);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr SendMessageW(IntPtr h, uint msg, IntPtr w, ref COPYDATASTRUCT cds);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern ushort RegisterClassExW(ref EV_WNDCLASSEX wc);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint st, int x, int y, int w, int h, IntPtr p, IntPtr m, IntPtr i, IntPtr lp);
    [DllImport("user32.dll")] private static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern bool PeekMessageW(out EV_MSG msg, IntPtr h, uint min, uint max, uint rm);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr DispatchMessageW(ref EV_MSG msg);

    private static IntPtr _evHwnd = IntPtr.Zero;
    private static EvWndProc _evProc;
    private static string _evItemsJson = "[]";
    private static int _evTotal = 0;
    private static int _evMaxWant = 40;
    private static bool _evGotReply = false;

    private static string ReadNullUtf16(byte[] b, int off) {
        if (off < 0 || off >= b.Length) return "";
        int e = off;
        while (e + 1 < b.Length && (b[e] != 0 || b[e + 1] != 0)) e += 2;
        return Encoding.Unicode.GetString(b, off, e - off);
    }

    private static IntPtr EvReplyProc(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp) {
        if (msg == 0x004A) { // WM_COPYDATA
            var cds = (COPYDATASTRUCT)Marshal.PtrToStructure(lp, typeof(COPYDATASTRUCT));
            if (cds.dwData == (IntPtr)1 && cds.cbData >= 28) {
                byte[] buf = new byte[cds.cbData];
                Marshal.Copy(cds.lpData, buf, 0, cds.cbData);
                _evTotal = BitConverter.ToInt32(buf, 8);
                int numItems = BitConverter.ToInt32(buf, 20);
                var sb = new StringBuilder("[");
                int written = 0;
                for (int i = 0; i < numItems && written < _evMaxWant; ++i) {
                    int off = 28 + i * 12;
                    if (off + 12 > buf.Length) break;
                    int fl = BitConverter.ToInt32(buf, off);
                    string fn = ReadNullUtf16(buf, BitConverter.ToInt32(buf, off + 4));
                    string pt = ReadNullUtf16(buf, BitConverter.ToInt32(buf, off + 8));
                    if (string.IsNullOrEmpty(fn)) continue;
                    if (!string.IsNullOrEmpty(pt) && pt.IndexOf("$Recycle.Bin", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                    string full = string.IsNullOrEmpty(pt) ? fn : (pt.TrimEnd('\\') + "\\" + fn);
                    if (written > 0) sb.Append(",");
                    sb.Append("{\"name\":\"").Append(JsonEsc(fn))
                      .Append("\",\"dir\":\"").Append(JsonEsc(pt))
                      .Append("\",\"path\":\"").Append(JsonEsc(full))
                      .Append("\",\"isDir\":").Append(((fl & 1) != 0) ? "true" : "false").Append("}");
                    written++;
                }
                sb.Append("]");
                _evItemsJson = sb.ToString();
                _evGotReply = true;
                return (IntPtr)1;
            }
        }
        return DefWindowProcW(hwnd, msg, wp, lp);
    }

    private static void EnsureEvWindow() {
        if (_evHwnd != IntPtr.Zero) return;
        _evProc = new EvWndProc(EvReplyProc);
        string cls = "YbEvIpc_" + Process.GetCurrentProcess().Id;
        var wc = new EV_WNDCLASSEX { cbSize = (uint)Marshal.SizeOf(typeof(EV_WNDCLASSEX)), lpfnWndProc = _evProc, lpszClassName = cls };
        RegisterClassExW(ref wc);
        _evHwnd = CreateWindowExW(0, cls, "", 0, 0, 0, 0, 0, (IntPtr)(-3), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
    }

    public static string EverythingSearchJson(string seq, string query, int maxResults) {
        IntPtr ev = FindWindowW("EVERYTHING_TASKBAR_NOTIFICATION", null);
        string inst = "1.4";
        if (ev == IntPtr.Zero) {
            ev = FindWindowW("EVERYTHING_TASKBAR_NOTIFICATION_(1.5a)", null);
            inst = "1.5a";
        }
        if (ev == IntPtr.Zero) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":false,\"state\":\"offline\",\"instance\":\"\",\"version\":\"\",\"dbLoaded\":false,\"total\":0,\"ms\":0,\"items\":[]}";
        }
        UIntPtr maj, min, rev, bld, loaded;
        IntPtr okVer = SendMessageTimeoutW(ev, 0x400, (UIntPtr)0, IntPtr.Zero, 2, 400, out maj);
        if (okVer == IntPtr.Zero || maj.ToUInt64() == 0) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":false,\"state\":\"unresponsive\",\"instance\":\"" + inst + "\",\"version\":\"\",\"dbLoaded\":false,\"total\":0,\"ms\":0,\"items\":[]}";
        }
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)1, IntPtr.Zero, 2, 300, out min);
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)2, IntPtr.Zero, 2, 300, out rev);
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)3, IntPtr.Zero, 2, 300, out bld);
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)401, IntPtr.Zero, 2, 300, out loaded);
        string ver = maj + "." + min + "." + rev + "." + bld;
        bool dbLoaded = loaded.ToUInt64() != 0;
        string state = inst == "1.5a" ? "connected_15a" : "connected";

        string cleanQ = (query ?? "").Trim();
        if (string.IsNullOrEmpty(cleanQ)) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":true,\"state\":\"" + state + "\",\"instance\":\"" + inst + "\",\"version\":\"" + ver + "\",\"dbLoaded\":" + (dbLoaded ? "true" : "false") + ",\"total\":0,\"ms\":0,\"items\":[]}";
        }

        EnsureEvWindow();
        if (_evHwnd == IntPtr.Zero) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":true,\"state\":\"" + state + "\",\"instance\":\"" + inst + "\",\"version\":\"" + ver + "\",\"dbLoaded\":" + (dbLoaded ? "true" : "false") + ",\"total\":0,\"ms\":0,\"items\":[]}";
        }
        _evMaxWant = Math.Max(1, Math.Min(80, maxResults > 0 ? maxResults : 40));
        int askCount = Math.Min(120, _evMaxWant + 25); // extra headroom to filter $Recycle.Bin cleanly
        int flags = (cleanQ.Contains("\\") || cleanQ.Contains(" ")) ? 4 : 0; // EVERYTHING_IPC_MATCHPATH
        byte[] qb = Encoding.Unicode.GetBytes(cleanQ + "\0");
        byte[] pay = new byte[20 + qb.Length];
        BitConverter.GetBytes((int)_evHwnd.ToInt64()).CopyTo(pay, 0);
        BitConverter.GetBytes(1).CopyTo(pay, 4);
        BitConverter.GetBytes(flags).CopyTo(pay, 8);
        BitConverter.GetBytes(0).CopyTo(pay, 12);
        BitConverter.GetBytes(askCount).CopyTo(pay, 16);
        Buffer.BlockCopy(qb, 0, pay, 20, qb.Length);
        IntPtr ptr = Marshal.AllocHGlobal(pay.Length);
        var sw = Stopwatch.StartNew();
        try {
            Marshal.Copy(pay, 0, ptr, pay.Length);
            var cds = new COPYDATASTRUCT { dwData = (IntPtr)2, cbData = pay.Length, lpData = ptr };
            _evItemsJson = "[]"; _evTotal = 0; _evGotReply = false;
            SendMessageW(ev, 0x004A, _evHwnd, ref cds);
            EV_MSG m;
            while (!_evGotReply && sw.ElapsedMilliseconds < 900) {
                while (PeekMessageW(out m, _evHwnd, 0, 0, 1)) DispatchMessageW(ref m);
                if (!_evGotReply) Thread.Sleep(2);
            }
        } finally {
            Marshal.FreeHGlobal(ptr);
        }
        return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":true,\"state\":\"" + state + "\",\"instance\":\"" + inst + "\",\"version\":\"" + ver + "\",\"dbLoaded\":" + (dbLoaded ? "true" : "false") + ",\"total\":" + _evTotal + ",\"ms\":" + sw.ElapsedMilliseconds + ",\"items\":" + _evItemsJson + "}";
    }

    private static bool trackActivity;
    private static bool trackApps = true;
    private static readonly Dictionary<string, string> _friendlyAppCache = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

    private static string JsonEsc(string s) {
        if (string.IsNullOrEmpty(s)) return "";
        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", "").Replace("\n", " ");
    }

    private static string ResolveExePath(uint pid) {
        if (pid == 0) return "";
        IntPtr h = OpenProcess(0x1000u, false, pid); // PROCESS_QUERY_LIMITED_INFORMATION
        if (h == IntPtr.Zero) return "";
        try {
            var sb = new StringBuilder(520);
            uint cap = (uint)sb.Capacity;
            if (QueryFullProcessImageNameW(h, 0, sb, ref cap) && cap > 0)
                return sb.ToString(0, (int)cap);
        } catch {} finally { CloseHandle(h); }
        return "";
    }

    // Fallback that reads the process name from the OS process table without opening a handle
    // (succeeds even when anti-cheat drivers or PPL deny PROCESS_QUERY_LIMITED_INFORMATION).
    public static string ResolveProcessName(uint pid) {
        if (pid == 0) return "";
        try {
            using (var p = Process.GetProcessById((int)pid)) {
                return (p.ProcessName ?? "").Trim();
            }
        } catch {
            return "";
        }
    }

    public static bool ResolveAppIdentity(string exePath, string processName, string windowTitle, out string appId, out string appName, out string appPath) {
        appId = ""; appName = ""; appPath = "";
        string exe = exePath ?? "";
        string stem = !string.IsNullOrEmpty(exe)
            ? Path.GetFileNameWithoutExtension(exe)
            : (processName ?? "").Trim();
        if (string.IsNullOrEmpty(stem)) {
            string cleanTitle = (windowTitle ?? "").Trim();
            if (string.IsNullOrEmpty(cleanTitle) || IsShellOverlay(cleanTitle)) return false;
            if (cleanTitle.Length > 40) cleanTitle = cleanTitle.Substring(0, 40).Trim();
            var slug = new StringBuilder(cleanTitle.Length);
            foreach (char ch in cleanTitle.ToLowerInvariant()) {
                if (char.IsLetterOrDigit(ch)) slug.Append(ch);
                else if (slug.Length > 0 && slug[slug.Length - 1] != '-') slug.Append('-');
            }
            string id = slug.ToString().Trim('-');
            if (string.IsNullOrEmpty(id)) return false;
            appId = "win-" + id;
            appName = cleanTitle;
            appPath = "";
            return true;
        }
        string low = stem.ToLowerInvariant();
        if (low == "yasb" || low == "lockapp" || low == "shellexperiencehost" || low == "searchhost" || low == "startmenuexperiencehost" || low == "applicationframehost")
            return false;
        appId = low;
        appPath = exe;
        appName = FriendlyAppName(exe, stem);
        return true;
    }

    private static string FriendlyAppName(string exePath, string stem) {
        if (string.IsNullOrEmpty(stem)) return "";
        string cached;
        if (!string.IsNullOrEmpty(exePath) && _friendlyAppCache.TryGetValue(exePath, out cached)) return cached;
        string name = "";
        try {
            if (!string.IsNullOrEmpty(exePath) && File.Exists(exePath)) {
                var vi = FileVersionInfo.GetVersionInfo(exePath);
                string desc = (vi.FileDescription ?? "").Trim();
                string prod = (vi.ProductName ?? "").Trim();
                if (!string.IsNullOrEmpty(desc) && desc.Length <= 40 && !desc.StartsWith("Windows", StringComparison.OrdinalIgnoreCase))
                    name = desc;
                else if (!string.IsNullOrEmpty(prod) && prod.Length <= 40 && !prod.Equals("Microsoft® Windows® Operating System", StringComparison.OrdinalIgnoreCase))
                    name = prod;
                else if (!string.IsNullOrEmpty(desc) && desc.Length <= 40)
                    name = desc;
            }
        } catch {}
        if (string.IsNullOrEmpty(name)) {
            string low = stem.ToLowerInvariant();
            if (low == "explorer") name = "File Explorer";
            else if (low == "code") name = "VS Code";
            else if (low == "msedge") name = "Microsoft Edge";
            else if (low == "chrome") name = "Google Chrome";
            else if (low == "firefox") name = "Firefox";
            else if (low == "windowsterminal" || low == "wt") name = "Windows Terminal";
            else if (low == "discord") name = "Discord";
            else if (low == "spotify") name = "Spotify";
            else name = char.ToUpperInvariant(stem[0]) + stem.Substring(1);
        }
        if (!string.IsNullOrEmpty(exePath)) _friendlyAppCache[exePath] = name;
        return name;
    }

    public static void ForegroundApp(out string appId, out string appName, out string appPath) {
        appId = ""; appName = ""; appPath = "";
        try {
            IntPtr fg = GetForegroundWindow();
            if (fg == IntPtr.Zero) return;
            var titleBuf = new StringBuilder(256);
            GetWindowTextW(fg, titleBuf, titleBuf.Capacity);
            string title = titleBuf.ToString();
            if (IsShellOverlay(title)) return;
            uint pid = 0;
            GetWindowThreadProcessId(fg, out pid);
            if (pid == 0) return;
            string exe = ResolveExePath(pid);
            string procName = string.IsNullOrEmpty(exe) ? ResolveProcessName(pid) : Path.GetFileNameWithoutExtension(exe);
            // Resolve real UWP / WinUI app process hosted inside ApplicationFrameHost
            if (procName.Equals("ApplicationFrameHost", StringComparison.OrdinalIgnoreCase)) {
                uint childPid = 0;
                EnumChildWindows(fg, delegate(IntPtr ch, IntPtr unused) {
                    uint cp = 0;
                    GetWindowThreadProcessId(ch, out cp);
                    if (cp != 0 && cp != pid) { childPid = cp; return false; }
                    return true;
                }, IntPtr.Zero);
                if (childPid != 0) {
                    string childExe = ResolveExePath(childPid);
                    if (!string.IsNullOrEmpty(childExe)) {
                        exe = childExe;
                        procName = Path.GetFileNameWithoutExtension(exe);
                    } else {
                        string childName = ResolveProcessName(childPid);
                        if (!string.IsNullOrEmpty(childName)) {
                            exe = "";
                            procName = childName;
                        }
                    }
                }
            }
            ResolveAppIdentity(exe, procName, title, out appId, out appName, out appPath);
        } catch {}
    }

    public static long IdleMilliseconds() {
        IntPtr data;
        int bytes;
        // WTSInfoEx, WTS_CURRENT_SESSION. The 8-byte aligned LEVEL1 union
        // starts with SessionId, SessionState and SessionFlags.
        if (!WTSQuerySessionInformationW(IntPtr.Zero, -1, 25, out data, out bytes)) return -2;
        try {
            if (bytes < 20 || Marshal.ReadInt32(data) != 1) return -2;
            if (Marshal.ReadInt32(data, 12) != 0 || Marshal.ReadInt32(data, 16) != 1) return -1;
        } finally { WTSFreeMemory(data); }
        LastInput input = new LastInput { size = (uint)Marshal.SizeOf(typeof(LastInput)) };
        if (!GetLastInputInfo(ref input)) return -2;
        return unchecked((uint)Environment.TickCount - input.tick);
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct GUITHREADINFO {
        public int cbSize;
        public int flags;
        public IntPtr hwndActive, hwndFocus, hwndCapture, hwndMenuOwner, hwndMoveSize, hwndCaret;
        public RECT rcCaret;
    }

    [DllImport("user32.dll")]
    private static extern bool IsWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    private static extern bool GetGUIThreadInfo(uint idThread, ref GUITHREADINFO lpgui);

    [DllImport("user32.dll")]
    private static extern IntPtr GetKeyboardLayout(uint idThread);

    [DllImport("imm32.dll")]
    private static extern IntPtr ImmGetDefaultIMEWnd(IntPtr hwnd);

    private static bool watchIme = false;

    // Input-transparent photos cannot receive Qt hover events. Sample only on request.
    [StructLayout(LayoutKind.Sequential)]
    private struct CursorPoint { public int X, Y; }
    [DllImport("user32.dll")]
    private static extern bool GetPhysicalCursorPos(out CursorPoint point);
    private static bool watchPhotos;
    private static CursorPoint? lastPhotoPoint;

    private static void CheckPhotoHover() {
        CursorPoint point;
        if (!GetPhysicalCursorPos(out point)) return;
        if (lastPhotoPoint.HasValue && lastPhotoPoint.Value.X == point.X && lastPhotoPoint.Value.Y == point.Y) return;
        lastPhotoPoint = point;
        Console.WriteLine("{\"photoX\":" + point.X + ",\"photoY\":" + point.Y + "}");
        Console.Out.Flush();
    }
    private static IntPtr lastImeTarget = IntPtr.Zero;

    private static bool IsShellProcess(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero) return true;
        var titleBuf = new StringBuilder(256);
        GetWindowTextW(hwnd, titleBuf, titleBuf.Capacity);
        if (IsShellOverlay(titleBuf.ToString())) return true;
        uint pid = 0;
        GetWindowThreadProcessId(hwnd, out pid);
        if (pid == 0) return true;
        string exe = ResolveExePath(pid);
        string stem = string.IsNullOrEmpty(exe) ? "" : Path.GetFileNameWithoutExtension(exe).ToLowerInvariant();
        return stem == "yasb" || stem == "shellexperiencehost" || stem == "textinputhost"
            || stem == "searchhost" || stem == "startmenuexperiencehost" || stem == "lockapp";
    }

    private static IntPtr ResolveImeTarget(IntPtr explicitTarget) {
        if (explicitTarget != IntPtr.Zero && IsWindow(explicitTarget) && !IsShellProcess(explicitTarget)) return explicitTarget;
        IntPtr fg = GetForegroundWindow();
        if (fg != IntPtr.Zero && !IsShellProcess(fg)) {
            lastImeTarget = fg;
            return fg;
        }
        if (lastImeTarget != IntPtr.Zero && IsWindow(lastImeTarget)) return lastImeTarget;
        return fg;
    }

    private static IntPtr ResolveImeFocusWindow(IntPtr target, out uint tid) {
        uint pid = 0;
        tid = GetWindowThreadProcessId(target, out pid);
        IntPtr focusHwnd = target;
        // UWP / WinUI apps run inside ApplicationFrameHost; resolve the hosted child window
        // so GetKeyboardLayout reads the real app thread instead of a stale frame host thread.
        if (pid != 0) {
            string exe = ResolveExePath(pid);
            string stem = string.IsNullOrEmpty(exe) ? "" : Path.GetFileNameWithoutExtension(exe);
            if (stem.Equals("ApplicationFrameHost", StringComparison.OrdinalIgnoreCase)) {
                IntPtr childHwnd = IntPtr.Zero;
                uint childTid = 0;
                EnumChildWindows(target, delegate(IntPtr ch, IntPtr unused) {
                    uint cp = 0;
                    uint ct = GetWindowThreadProcessId(ch, out cp);
                    if (cp != 0 && cp != pid && ct != 0) {
                        childHwnd = ch;
                        childTid = ct;
                        return false;
                    }
                    return true;
                }, IntPtr.Zero);
                if (childHwnd != IntPtr.Zero && childTid != 0) {
                    focusHwnd = childHwnd;
                    tid = childTid;
                }
            }
        }
        var gti = new GUITHREADINFO { cbSize = Marshal.SizeOf(typeof(GUITHREADINFO)) };
        if (tid != 0 && GetGUIThreadInfo(tid, ref gti) && gti.hwndFocus != IntPtr.Zero) {
            focusHwnd = gti.hwndFocus;
            uint fpid = 0;
            uint ftid = GetWindowThreadProcessId(focusHwnd, out fpid);
            if (ftid != 0) tid = ftid;
        }
        return focusHwnd;
    }

    private static string QueryImeJson(IntPtr explicitTarget) {
        try {
            IntPtr target = ResolveImeTarget(explicitTarget);
            if (target == IntPtr.Zero) {
                return "{\"type\":\"ime\",\"langId\":0,\"primary\":0,\"supported\":false,\"open\":false,\"conv\":0,\"hwnd\":0}";
            }
            uint tid = 0;
            IntPtr focusHwnd = ResolveImeFocusWindow(target, out tid);
            IntPtr hkl = GetKeyboardLayout(tid);
            int langId = (int)((long)hkl & 0xFFFF);
            int primary = langId & 0x3FF;
            bool supported = (primary == 0x11 || primary == 0x04 || primary == 0x12);
            bool isOpen = false;
            int conv = 0;
            if (supported) {
                IntPtr imeWnd = ImmGetDefaultIMEWnd(focusHwnd);
                if (imeWnd == IntPtr.Zero) imeWnd = ImmGetDefaultIMEWnd(target);
                if (imeWnd != IntPtr.Zero) {
                    UIntPtr openRes, convRes;
                    if (SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0005, IntPtr.Zero, 2, 180, out openRes) != IntPtr.Zero)
                        isOpen = openRes != UIntPtr.Zero;
                    if (SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0001, IntPtr.Zero, 2, 180, out convRes) != IntPtr.Zero)
                        conv = (int)(ulong)convRes;
                }
            }
            return "{\"type\":\"ime\",\"langId\":" + langId + ",\"primary\":" + primary
                + ",\"supported\":" + (supported ? "true" : "false")
                + ",\"open\":" + (isOpen ? "true" : "false")
                + ",\"conv\":" + conv + ",\"hwnd\":" + ((long)target) + "}";
        } catch {
            return "{\"type\":\"ime\",\"langId\":0,\"primary\":0,\"supported\":false,\"open\":false,\"conv\":0,\"hwnd\":0}";
        }
    }

    private static string SetImeModeJson(IntPtr explicitTarget, bool open, int conv) {
        try {
            IntPtr target = ResolveImeTarget(explicitTarget);
            if (target != IntPtr.Zero) {
                uint tid = 0;
                IntPtr focusHwnd = ResolveImeFocusWindow(target, out tid);
                IntPtr imeWnd = ImmGetDefaultIMEWnd(focusHwnd);
                if (imeWnd == IntPtr.Zero) imeWnd = ImmGetDefaultIMEWnd(target);
                if (imeWnd != IntPtr.Zero) {
                    UIntPtr tmp;
                    SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0006, (IntPtr)(open ? 1 : 0), 2, 220, out tmp);
                    if (conv >= 0) {
                        SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0002, (IntPtr)conv, 2, 220, out tmp);
                    }
                }
            }
        } catch {}
        return QueryImeJson(explicitTarget);
    }

    private static void OpenLocalPathAsync(string targetPath, bool reveal) {
        if (string.IsNullOrEmpty(targetPath)) return;
        string clean = targetPath.Trim();
        if (clean.StartsWith("file:///", StringComparison.OrdinalIgnoreCase)) {
            try { clean = Uri.UnescapeDataString(clean.Substring(8)).Replace('/', '\\'); } catch {}
        }
        // Run ShellExecute on an isolated background STA thread so slow file handlers,
        // UAC prompts, or DDE apps never block the YASB Qt UI thread or the daemon loop.
        var worker = new Thread(delegate() {
            try {
                if (reveal) {
                    var psi = new ProcessStartInfo {
                        FileName = "explorer.exe",
                        Arguments = "/select,\"" + clean.Replace("\"", "") + "\"",
                        UseShellExecute = true
                    };
                    var p = Process.Start(psi);
                    if (p != null) p.Dispose();
                } else {
                    var psi = new ProcessStartInfo {
                        FileName = clean,
                        UseShellExecute = true
                    };
                    try {
                        if (File.Exists(clean)) {
                            string dir = Path.GetDirectoryName(clean);
                            if (!string.IsNullOrEmpty(dir) && Directory.Exists(dir))
                                psi.WorkingDirectory = dir;
                        }
                    } catch {}
                    var p = Process.Start(psi);
                    if (p != null) p.Dispose();
                }
            } catch {}
        });
        worker.IsBackground = true;
        try { worker.SetApartmentState(ApartmentState.STA); } catch {}
        worker.Start();
    }

    private static void DispatchCmd(string raw, ref string lastSeq, ref string lastImeJson, bool checkDup) {
        if (string.IsNullOrEmpty(raw)) return;
        string seq = JsonString(raw, "seq");
        if (checkDup && !string.IsNullOrEmpty(seq) && seq == lastSeq) return;
        if (!string.IsNullOrEmpty(seq)) lastSeq = seq;
        string action = JsonString(raw, "action");
        if (action == "screenTime") {
            trackActivity = JsonBool(raw, "enabled");
            trackApps = FindJsonValue(raw, "trackApps") < 0 ? true : JsonBool(raw, "trackApps");
        } else if (action == "openPath" || action == "revealPath") {
            OpenLocalPathAsync(JsonString(raw, "path"), action == "revealPath");
        } else if (action == "photoHover") {
            watchPhotos = JsonBool(raw, "enabled");
            lastPhotoPoint = null;
        } else if (action == "imeWatch") {
            watchIme = JsonBool(raw, "enabled");
            if (watchIme) {
                lastImeJson = QueryImeJson(IntPtr.Zero);
                Console.WriteLine(lastImeJson);
                Console.Out.Flush();
            }
        } else if (action == "imeQuery") {
            long targetHwnd = JsonLong(raw, "hwnd", 0);
            lastImeJson = QueryImeJson((IntPtr)targetHwnd);
            Console.WriteLine(lastImeJson);
            Console.Out.Flush();
        } else if (action == "imeSet") {
            long targetHwnd = JsonLong(raw, "hwnd", 0);
            bool open = JsonBool(raw, "open");
            int conv = JsonInt(raw, "conv", -1);
            lastImeJson = SetImeModeJson((IntPtr)targetHwnd, open, conv);
            Console.WriteLine(lastImeJson);
            Console.Out.Flush();
        } else if (action == "everythingSearch") {
            string q = JsonString(raw, "query");
            int max = JsonInt(raw, "max", 40);
            Console.WriteLine(EverythingSearchJson(seq, q, max));
            Console.Out.Flush();
        } else if (action == "toggleLockKey") {
            int vk = JsonInt(raw, "vk", 0);
            if (vk == 0x14 || vk == 0x90 || vk == 0x91 || vk == 0x2D) {
                var keys = new[] { Key((ushort)vk, false), Key((ushort)vk, true) };
                SendInput(2, keys, Marshal.SizeOf(typeof(INPUT)));
            }
        } else if (action == "sound") {
            string wav = JsonString(raw, "wav");
            bool noStop = JsonBool(raw, "noStop");
            bool okS = PlayWav(wav, noStop);
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"played\":" + (okS ? "true" : "false") + "}");
            Console.Out.Flush();
        } else if (action == "copyPaste") {
            string text = JsonString(raw, "text");
            long target = JsonLong(raw, "target", 0);
            int delayMs = JsonInt(raw, "delayMs", 50);
            bool doPaste = JsonBool(raw, "paste");
            uint clipSeq;
            bool okC = SetClipboardUnicode(text, out clipSeq);
            bool pasted = okC && doPaste && PasteToTarget(target, clipSeq, delayMs);
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"action\":\"copyPaste\",\"ok\":" + (okC ? "true" : "false") + ",\"clipSeq\":" + clipSeq + ",\"pasted\":" + (pasted ? "true" : "false") + "}");
            Console.Out.Flush();
        } else {
            string title = JsonString(raw, "title");
            if (!string.IsNullOrEmpty(title)) {
                string mode = JsonString(raw, "mode");
                int dark = JsonInt(raw, "dark", 0);
                int alpha = JsonInt(raw, "alpha", -1);
                bool square = JsonBool(raw, "square");
                int tl = JsonInt(raw, "tl", -1);
                int tr = JsonInt(raw, "tr", -1);
                int br = JsonInt(raw, "br", -1);
                int bl = JsonInt(raw, "bl", -1);
                int bw = JsonInt(raw, "bw", 0);
                int bh = JsonInt(raw, "bh", 0);
                bool ok = ApplyNow(title, mode, dark, alpha, square, tl, tr, br, bl, bw, bh);
                Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"applied\":" + (ok ? "true" : "false") + "}");
                Console.Out.Flush();
            }
        }
    }

    // Native C# event-driven loop: FileSystemWatcher fires on the .NET threadpool and signals
    // AutoResetEvent in < 1 ms (unlike PowerShell Register-ObjectEvent which stalled until WaitOne timed out!).
    public static void RunLoop(string dir, string legacyFile, string soundsDir) {
        if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir)) {
            Directory.CreateDirectory(dir);
        }
        PreloadSounds(soundsDir);

        string lastSeq = "";
        string lastScreens = null;
        string lastImeJson = null;
        long lastFsCheck = 0, lastActivityCheck = 0, lastImeCheck = 0;

        using (var signal = new AutoResetEvent(false))
        using (var watcher = new FileSystemWatcher(dir, "bdq_*.json"))
        using (var legacyWatcher = new FileSystemWatcher(dir, Path.GetFileName(legacyFile))) {
            watcher.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.FileName | NotifyFilters.Size;
            legacyWatcher.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.FileName | NotifyFilters.Size;
            FileSystemEventHandler onChange = delegate(object s, FileSystemEventArgs e) { signal.Set(); };
            RenamedEventHandler onRename = delegate(object s, RenamedEventArgs e) { signal.Set(); };
            watcher.Created += onChange;
            watcher.Changed += onChange;
            watcher.Renamed += onRename;
            legacyWatcher.Created += onChange;
            legacyWatcher.Changed += onChange;
            legacyWatcher.Renamed += onRename;
            watcher.EnableRaisingEvents = true;
            legacyWatcher.EnableRaisingEvents = true;

            Console.WriteLine("{\"ready\":true}");
            Console.Out.Flush();

            while (true) {
                // 1. Immediately drain queued bdq_*.json commands BEFORE doing fullscreen polling
                try {
                    string[] files = Directory.GetFiles(dir, "bdq_*.json");
                    if (files.Length > 1) Array.Sort(files, StringComparer.OrdinalIgnoreCase);
                    string pendingSoundRaw = null;
                    bool pendingSoundNoStop = true;

                    for (int i = 0; i < files.Length; ++i) {
                        string fp = files[i];
                        string raw = ReadAllWithRetry(fp);
                        try { File.Delete(fp); } catch {}
                        if (string.IsNullOrEmpty(raw)) continue;
                        if (JsonString(raw, "action") == "sound") {
                            bool ns = JsonBool(raw, "noStop");
                            if (pendingSoundRaw == null || !ns || pendingSoundNoStop) {
                                pendingSoundRaw = raw;
                                pendingSoundNoStop = ns;
                            }
                        } else {
                            DispatchCmd(raw, ref lastSeq, ref lastImeJson, false);
                        }
                    }
                    if (pendingSoundRaw != null) {
                        DispatchCmd(pendingSoundRaw, ref lastSeq, ref lastImeJson, false);
                    }
                } catch {}

                // Legacy single-file fallback
                if (!string.IsNullOrEmpty(legacyFile) && File.Exists(legacyFile)) {
                    try {
                        string rawLegacy = ReadAllWithRetry(legacyFile);
                        DispatchCmd(rawLegacy, ref lastSeq, ref lastImeJson, true);
                    } catch {}
                }

                // Throttle the scan even when audio commands wake the watcher.
                long nowMs = (Stopwatch.GetTimestamp() * 1000L) / Stopwatch.Frequency;
                if (lastScreens == null || nowMs - lastFsCheck >= 160) {
                    lastFsCheck = nowMs;
                    if (watchPhotos) CheckPhotoHover();
                    string screens = CoveredScreens();
                    if (screens != lastScreens) {
                        lastScreens = screens;
                        Console.WriteLine("{\"covered\":" + screens + "}");
                        Console.Out.Flush();
                    }
                }

                if (watchIme && nowMs - lastImeCheck >= 350) {
                    lastImeCheck = nowMs;
                    string imeJson = QueryImeJson(IntPtr.Zero);
                    if (imeJson != lastImeJson) {
                        lastImeJson = imeJson;
                        Console.WriteLine(imeJson);
                        Console.Out.Flush();
                    }
                }

                if (trackActivity && nowMs - lastActivityCheck >= 5000) {
                    lastActivityCheck = nowMs;
                    long idleVal = IdleMilliseconds();
                    if (trackApps && idleVal >= 0) {
                        string aid, aname, apath;
                        ForegroundApp(out aid, out aname, out apath);
                        Console.WriteLine("{\"idleMs\":" + idleVal + ",\"appId\":\"" + JsonEsc(aid) + "\",\"appName\":\"" + JsonEsc(aname) + "\",\"appPath\":\"" + JsonEsc(apath) + "\"}");
                    } else {
                        Console.WriteLine("{\"idleMs\":" + idleVal + "}");
                    }
                    Console.Out.Flush();
                }
                signal.WaitOne(160);
            }
        }
    }
}
