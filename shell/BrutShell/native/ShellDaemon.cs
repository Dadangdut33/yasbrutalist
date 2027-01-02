using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Diagnostics;
using System.Runtime.InteropServices;

// Core resident Windows helper loop and IPC command dispatcher.
// All subsystems compile into one partial class so the shell keeps a single
// low-RAM, low-latency helper process instead of spawning per-feature daemons.
public static partial class YbShellDaemon {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    private delegate bool WindowVisitor(IntPtr hwnd, IntPtr data);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindowW(string lpClassName, string lpWindowName);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);

    [DllImport("user32.dll")]
    private static extern bool EnumChildWindows(IntPtr hwndParent, WindowVisitor callback, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SendMessageTimeoutW(IntPtr h, uint msg, UIntPtr w, IntPtr l, uint flags, uint timeout, out UIntPtr res);

    private static string JsonEsc(string s) {
        if (string.IsNullOrEmpty(s)) return "";
        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", "").Replace("\n", " ");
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
            ToggleLockKey(JsonInt(raw, "vk", 0));
        } else if (action == "sound") {
            string wav = JsonString(raw, "wav");
            bool noStop = JsonBool(raw, "noStop");
            bool okS = PlayWav(wav, noStop);
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"played\":" + (okS ? "true" : "false") + "}");
            Console.Out.Flush();
        } else if (action == "attachWallpaper") {
            string title = JsonString(raw, "title");
            int wx = JsonInt(raw, "x", 0);
            int wy = JsonInt(raw, "y", 0);
            int ww = JsonInt(raw, "w", 0);
            int wh = JsonInt(raw, "h", 0);
            bool okW = AttachWallpaperLayer(title, wx, wy, ww, wh);
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"action\":\"attachWallpaper\",\"ok\":" + (okW ? "true" : "false") + "}");
            Console.Out.Flush();
        } else if (action == "detachWallpaper") {
            string title = JsonString(raw, "title");
            bool okD = DetachWallpaperLayer(title);
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"action\":\"detachWallpaper\",\"ok\":" + (okD ? "true" : "false") + "}");
            Console.Out.Flush();
        } else if (action == "getSystemWallpaper") {
            string wp = GetSystemWallpaperPath();
            Console.WriteLine("{\"seq\":\"" + seq.Replace("\"", "") + "\",\"action\":\"getSystemWallpaper\",\"path\":\"" + JsonEsc(wp) + "\"}");
            Console.Out.Flush();
        } else if (action == "syncAccent") {
            SyncWindowsAccentAsync(JsonString(raw, "path"), JsonString(raw, "color"));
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
        long lastFsCheck = 0, lastActivityCheck = 0, lastImeCheck = 0, lastWpCheck = 0;

        using (var signal = new AutoResetEvent(false))
        using (var watcher = new FileSystemWatcher(dir, "sdq_*.json"))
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
                // 1. Immediately drain queued sdq_*.json commands BEFORE doing fullscreen polling
                try {
                    string[] files = Directory.GetFiles(dir, "sdq_*.json");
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

                if (attachedWallpapers.Count > 0 && nowMs - lastWpCheck >= 160) {
                    lastWpCheck = nowMs;
                    EnsureWallpapersAttached();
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
