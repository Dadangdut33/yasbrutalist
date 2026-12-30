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

    [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
    public static extern bool PlaySoundW(string pszSound, IntPtr hmod, uint fdwSound);

    [DllImport("winmm.dll", EntryPoint = "PlaySoundW")]
    public static extern bool PlaySoundMem(IntPtr pszSound, IntPtr hmod, uint fdwSound);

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
                || title.StartsWith("Desktop widget", StringComparison.OrdinalIgnoreCase)
                || title.Equals("Desktop grid", StringComparison.OrdinalIgnoreCase))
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

            int style = GetWindowLong(hwnd, -16); // GWL_STYLE
            const int WS_CAPTION = 0x00C00000;
            const int WS_POPUP = unchecked((int)0x80000000);
            bool borderlessOrPopup = (style & WS_CAPTION) != WS_CAPTION || (style & WS_POPUP) != 0;
            return borderlessOrPopup;
        } catch {
            return false;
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
            int cornerPref = 2; // DWMWCP_ROUND
            DwmSetWindowAttribute(hwnd, 33, ref cornerPref, 4);
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            if (mode == "blur") {
                return SetAccent(hwnd, 3, 2, abgr); // ACCENT_ENABLE_BLURBEHIND
            }
            return SetAccent(hwnd, 4, 2, abgr); // ACCENT_ENABLE_ACRYLICBLURBEHIND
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

    private static void DispatchCmd(string raw, ref string lastSeq, bool checkDup) {
        if (string.IsNullOrEmpty(raw)) return;
        string seq = JsonString(raw, "seq");
        if (checkDup && !string.IsNullOrEmpty(seq) && seq == lastSeq) return;
        if (!string.IsNullOrEmpty(seq)) lastSeq = seq;
        string action = JsonString(raw, "action");
        if (action == "sound") {
            string wav = JsonString(raw, "wav");
            bool noStop = JsonBool(raw, "noStop");
            bool okS = PlayWav(wav, noStop);
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"played\":" + (okS ? "true" : "false") + "}");
            Console.Out.Flush();
        } else {
            string title = JsonString(raw, "title");
            if (!string.IsNullOrEmpty(title)) {
                string mode = JsonString(raw, "mode");
                int dark = JsonInt(raw, "dark", 0);
                int alpha = JsonInt(raw, "alpha", -1);
                bool ok = ApplyNow(title, mode, dark, alpha);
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
        bool hasLastFs = false;
        bool lastFs = false;
        long lastFsCheck = 0;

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
                            DispatchCmd(raw, ref lastSeq, false);
                        }
                    }
                    if (pendingSoundRaw != null) {
                        DispatchCmd(pendingSoundRaw, ref lastSeq, false);
                    }
                } catch {}

                // Legacy single-file fallback
                if (!string.IsNullOrEmpty(legacyFile) && File.Exists(legacyFile)) {
                    try {
                        string rawLegacy = ReadAllWithRetry(legacyFile);
                        DispatchCmd(rawLegacy, ref lastSeq, true);
                    } catch {}
                }

                // 2. Poll fullscreen state at most every 450 ms so sound wakes never waste CPU on GetWindowRect
                long nowMs = (Stopwatch.GetTimestamp() * 1000L) / Stopwatch.Frequency;
                if (!hasLastFs || (nowMs - lastFsCheck) >= 450) {
                    lastFsCheck = nowMs;
                    bool fsNow = IsFullscreen();
                    if (!hasLastFs || fsNow != lastFs) {
                        hasLastFs = true;
                        lastFs = fsNow;
                        Console.WriteLine("{\"fullscreen\":" + (fsNow ? "true" : "false") + "}");
                        Console.Out.Flush();
                    }
                }

                signal.WaitOne(500);
            }
        }
    }
}
"@

$dir = Split-Path -Parent $CommandFile
$soundsDir = Join-Path $PSScriptRoot "sounds"
[YbBackdropDaemon]::RunLoop($dir, $CommandFile, $soundsDir)
