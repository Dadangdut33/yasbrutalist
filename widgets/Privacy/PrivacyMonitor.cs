using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace Yasbrutalist.Privacy
{
    public static class PrivacyMonitor
    {
        public static readonly AutoResetEvent Changed = new AutoResetEvent(false);
        public static readonly AudioActivity Audio = new AudioActivity();
        public static readonly CameraActivity Camera = new CameraActivity();
        public static readonly ScreenShareActivity ScreenShare = new ScreenShareActivity();
        static ScreenshotActivity screenshots;

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool QueryFullProcessImageNameW(IntPtr proc, int flags, System.Text.StringBuilder buf, ref int size);
        [DllImport("kernel32.dll")]
        static extern bool CloseHandle(IntPtr handle);

        public static string App(int pid)
        {
            if (pid <= 0) return "Windows app";
            IntPtr h = OpenProcess(0x1000u, false, (uint)pid); // PROCESS_QUERY_LIMITED_INFORMATION
            if (h != IntPtr.Zero) {
                try {
                    var buf = new System.Text.StringBuilder(260);
                    int size = buf.Capacity;
                    if (QueryFullProcessImageNameW(h, 0, buf, ref size) && size > 0) {
                        string name = Path.GetFileNameWithoutExtension(buf.ToString(0, size));
                        if (!String.IsNullOrEmpty(name)) return name;
                    }
                } finally { CloseHandle(h); }
            }
            try { using (var app = Process.GetProcessById(pid)) return app.ProcessName; }
            catch { return "Windows app"; }
        }

        public static void Start(bool watch, string folder)
        {
            Audio.Start();
            Camera.Start();
            ScreenShare.Start(watch);
            if (watch) {
                var loop = new Thread(() => {
                    try {
                        screenshots = new ScreenshotActivity(folder);
                        Application.Run();
                    } catch (Exception) { }
                }) { IsBackground = true };
                loop.SetApartmentState(ApartmentState.STA);
                loop.Start();
            }
            Audio.Ready.WaitOne(1500);
        }

        public static string Screenshot {
            get { return screenshots == null ? "" : screenshots.Recent; }
        }
    }

    // Media Foundation supplies the processes streaming from cameras without
    // opening a capture device or requesting frames.
    [ComVisible(true), ClassInterface(ClassInterfaceType.None)]
    public sealed class CameraActivity : IReportCallback
    {
        [DllImport("mfplat.dll")] static extern int MFStartup(int version, int flags);
        [DllImport("mfsensorgroup.dll")] static extern int MFCreateSensorActivityMonitor(
            IReportCallback callback, out IMonitor monitor);

        IMonitor monitor;
        public volatile string[] Active = new string[0];
        public bool Available { get { return monitor != null; } }

        public void Start()
        {
            try {
                Marshal.ThrowExceptionForHR(MFStartup(0x20070, 1));
                Marshal.ThrowExceptionForHR(MFCreateSensorActivityMonitor(this, out monitor));
                monitor.Start();
            } catch (Exception) { monitor = null; }
        }

        public void OnActivitiesReport(IReports reports)
        {
            var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            try {
                int total;
                reports.Count(out total);
                for (int i = 0; i < total; i++) {
                    IReport report;
                    reports.Item(i, out report);
                    try {
                        int count;
                        report.Count(out count);
                        for (int j = 0; j < count; j++) {
                            IActivity activity;
                            report.Item(j, out activity);
                            try {
                                int streaming, pid;
                                activity.Streaming(out streaming);
                                if (streaming == 0) continue;
                                activity.ProcessId(out pid);
                                names.Add(PrivacyMonitor.App(pid));
                            } finally { Marshal.ReleaseComObject(activity); }
                        }
                    } finally { Marshal.ReleaseComObject(report); }
                }
                Active = new List<string>(names).ToArray();
                PrivacyMonitor.Changed.Set();
            } catch (COMException) { }
        }
    }

    [ComImport, Guid("D0CEF145-B3F4-4340-A2E5-7A5080CA05CB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMonitor { void Start(); void Stop(); }
    [ComVisible(true), Guid("DE5072EE-DBE3-46DC-8A87-B6F631194751"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IReportCallback { void OnActivitiesReport(IReports reports); }
    [ComImport, Guid("683F7A5E-4A19-43CD-B1A9-DBF4AB3F7777"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IReports { void Count(out int count); void Item(int index, out IReport report); }
    [ComImport, Guid("3E8C4BE1-A8C2-4528-90DE-2851BDE5FEAD"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IReport {
        void SkipName(); void SkipLink();
        void Count(out int count);
        void Item(int index, out IActivity activity);
    }
    [ComImport, Guid("39DC7F4A-B141-4719-813C-A7F46162A2B8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IActivity { void ProcessId(out int pid); void Streaming(out int streaming); }

    // Listen only for image formats and the producer PID. Never open the
    // clipboard or load the file. Keep a completed capture visible for 5s.
    public sealed class ScreenshotActivity : NativeWindow
    {
        [DllImport("user32.dll")] static extern bool AddClipboardFormatListener(IntPtr window);
        [DllImport("user32.dll")] static extern IntPtr GetClipboardOwner();
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out int pid);
        [DllImport("user32.dll")] static extern bool IsClipboardFormatAvailable(uint format);
        [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern uint RegisterClipboardFormat(string name);
        readonly uint png = RegisterClipboardFormat("PNG");
        readonly List<FileSystemWatcher> watchers = new List<FileSystemWatcher>();
        readonly object sync = new object();
        readonly Stopwatch age = new Stopwatch();
        string last = "";

        public ScreenshotActivity(string folder)
        {
            CreateHandle(new CreateParams { Parent = new IntPtr(-3) }); // HWND_MESSAGE
            AddClipboardFormatListener(Handle);
            var pictures = Environment.GetFolderPath(Environment.SpecialFolder.MyPictures);
            var documents = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
            Watch(pictures, "Screenshots", "Screenshots folder");
            if (!String.IsNullOrWhiteSpace(folder)) {
                string dir = Environment.ExpandEnvironmentVariables(folder);
                if (Directory.Exists(dir) && Path.IsPathRooted(dir) && Directory.GetParent(dir) != null &&
                    !String.Equals(dir, Path.Combine(pictures, "Screenshots"), StringComparison.OrdinalIgnoreCase))
                    Watch(dir, "", "Screenshots folder");
            }
            Watch(documents, @"ShareX\Screenshots", "ShareX");
            Watch(pictures, @"ShareX\Screenshots", "ShareX");
        }

        void Watch(string root, string relative, string app)
        {
            if (String.IsNullOrEmpty(root)) return;
            var dir = Path.Combine(root, relative);
            if (!Directory.Exists(dir)) return;
            try {
                var files = new FileSystemWatcher(dir);
                files.NotifyFilter = NotifyFilters.FileName;
                files.IncludeSubdirectories = true;
                files.Created += (sender, e) => {
                    if (IsImage(e.Name)) Record(app);
                };
                files.EnableRaisingEvents = true;
                watchers.Add(files);
            } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }

        public static bool IsImage(string name)
        {
            switch (Path.GetExtension(name).ToLowerInvariant()) {
                case ".png": case ".jpg": case ".jpeg": case ".webp": case ".bmp": return true;
                default: return false;
            }
        }

        public static string Source(string process)
        {
            switch (process.ToLowerInvariant()) {
                case "sharex": return "ShareX";
                case "snippingtool": case "screensketch": case "screenclippinghost":
                case "screenclipping": return "Snipping Tool";
                default: return "";
            }
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == 0x031D && (IsClipboardFormatAvailable(8) || IsClipboardFormatAvailable(2)
                || IsClipboardFormatAvailable(17) || IsClipboardFormatAvailable(png))) {
                int pid;
                GetWindowThreadProcessId(GetClipboardOwner(), out pid);
                if (pid > 0) Record(Source(PrivacyMonitor.App(pid)));
            }
            base.WndProc(ref m);
        }

        void Record(string app)
        {
            if (app.Length == 0) return;
            lock (sync) {
                if (app == "Screenshots folder" && age.IsRunning && age.ElapsedMilliseconds < 800) return;
                age.Restart();
                last = app;
            }
            PrivacyMonitor.Changed.Set();
        }

        public string Recent {
            get { lock (sync) return age.ElapsedMilliseconds < 5000 ? last : ""; }
        }
    }

    // Detects active screen sharing across browsers (Chrome/Edge/Brave/Firefox WebRTC sharing bars),
    // meeting/chat apps (Zoom, Teams, Discord, Slack, Webex), remote tools, and the native Windows
    // Graphics Capture yellow border window without hooking global UI events.
    public sealed class ScreenShareActivity
    {
        delegate bool EnumWindowsProc(IntPtr hwnd, IntPtr lParam);
        [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc proc, IntPtr lParam);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr hwnd, System.Text.StringBuilder buf, int max);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr hwnd, System.Text.StringBuilder buf, int max);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out int pid);

        [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
        [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr proc, out uint exitCode);
        [DllImport("kernel32.dll")] static extern bool GetProcessTimes(IntPtr proc, out long creation, out long exit, out long kernel, out long user);
        [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr CreateToolhelp32Snapshot(uint flags, uint th32ProcessID);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool Process32FirstW(IntPtr snap, ref PROCESSENTRY32W entry);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool Process32NextW(IntPtr snap, ref PROCESSENTRY32W entry);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct PROCESSENTRY32W
        {
            public uint dwSize;
            public uint cntUsage;
            public uint th32ProcessID;
            public IntPtr th32DefaultHeapID;
            public uint th32ModuleID;
            public uint cntThreads;
            public uint th32ParentProcessID;
            public int pcPriClassBase;
            public uint dwFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
            public string szExeFile;
        }

        public volatile string[] Active = new string[0];
        public volatile bool HasCaptureBorder = false;
        string lastKey = "";

        sealed class DiscordLogTracker
        {
            public string ProcessName;
            public string FolderName;
            public string Label;
            public long Offset = -1;
            public bool Sharing = false;
            public long ProcStartTicks = 0;
            public DateTime ProcStartLocal = DateTime.MinValue;
            public IntPtr ProcHandle = IntPtr.Zero;
            public long LastProbeTick = 0;
            public long LastLogWriteTicks = 0;
        }

        readonly DiscordLogTracker[] discordTrackers = new[] {
            new DiscordLogTracker { ProcessName = "Discord", FolderName = "discord", Label = "Discord" },
            new DiscordLogTracker { ProcessName = "DiscordPTB", FolderName = "discordptb", Label = "Discord PTB" },
            new DiscordLogTracker { ProcessName = "DiscordCanary", FolderName = "discordcanary", Label = "Discord Canary" }
        };

        public void Start(bool watch)
        {
            ScanOnce();
            if (!watch) return;
            var loop = new Thread(() => {
                while (true) {
                    Thread.Sleep(2500);
                    try { ScanOnce(); } catch (Exception) { }
                }
            }) { IsBackground = true };
            loop.Start();
        }

        // Pure state-machine transition for Discord's renderer_js.log stream lines.
        // Only "capturing desktop (" triggers sharing=true, so watching someone else's
        // stream never causes a false positive.
        public static bool ApplyDiscordLogLine(bool currentSharing, string line, DateTime minLocalTime)
        {
            if (String.IsNullOrEmpty(line)) return currentSharing;
            bool isStart = line.IndexOf("[Connection(stream)] capturing desktop", StringComparison.OrdinalIgnoreCase) >= 0;
            bool isStop =
                (line.IndexOf(", stream)] Destroy RTCConnection", StringComparison.OrdinalIgnoreCase) >= 0) ||
                (line.IndexOf("[RTCControlSocket(stream)] CLOSE", StringComparison.OrdinalIgnoreCase) >= 0) ||
                (line.IndexOf("[Connection(stream)] Connection state change:", StringComparison.OrdinalIgnoreCase) >= 0 &&
                 line.IndexOf("=> DISCONNECTED", StringComparison.OrdinalIgnoreCase) >= 0) ||
                (line.IndexOf("[Connection(stream)]", StringComparison.OrdinalIgnoreCase) >= 0 &&
                 (line.IndexOf("stop capturing", StringComparison.OrdinalIgnoreCase) >= 0 ||
                  line.IndexOf("stopped capturing", StringComparison.OrdinalIgnoreCase) >= 0));
            if (!isStart && !isStop) return currentSharing;

            // Ignore log entries written before the currently running Discord process started.
            if (minLocalTime != DateTime.MinValue && line.Length >= 21 && line[0] == '[') {
                DateTime ts;
                if (DateTime.TryParseExact(
                        line.Substring(1, 19), "yyyy-MM-dd HH:mm:ss",
                        System.Globalization.CultureInfo.InvariantCulture,
                        System.Globalization.DateTimeStyles.None, out ts)) {
                    if (ts < minLocalTime) return currentSharing;
                }
            }
            if (isStart) return true;
            if (isStop) return false;
            return currentSharing;
        }

        static bool IsHandleAlive(IntPtr handle)
        {
            if (handle == IntPtr.Zero) return false;
            uint code;
            return GetExitCodeProcess(handle, out code) && code == 259u; // STILL_ACTIVE
        }

        static void ClearHandle(DiscordLogTracker t)
        {
            if (t.ProcHandle != IntPtr.Zero) {
                CloseHandle(t.ProcHandle);
                t.ProcHandle = IntPtr.Zero;
            }
        }

        // Single Win32 Toolhelp32 scan (no .NET perf counters) to locate the earliest running
        // instance of a Discord client and cache a lightweight query handle to it.
        static bool TryFindEarliestProcess(string processName, out IntPtr cachedHandle, out DateTime startLocal)
        {
            cachedHandle = IntPtr.Zero;
            startLocal = DateTime.MinValue;
            string exeName = processName + ".exe";
            IntPtr snap = CreateToolhelp32Snapshot(0x00000002u, 0); // TH32CS_SNAPPROCESS
            if (snap == IntPtr.Zero || snap == new IntPtr(-1)) return false;
            try {
                var entry = new PROCESSENTRY32W { dwSize = (uint)Marshal.SizeOf(typeof(PROCESSENTRY32W)) };
                if (!Process32FirstW(snap, ref entry)) return false;
                DateTime earliest = DateTime.MaxValue;
                IntPtr bestHandle = IntPtr.Zero;
                bool anyFound = false;
                do {
                    if (!String.Equals(entry.szExeFile, exeName, StringComparison.OrdinalIgnoreCase)) continue;
                    anyFound = true;
                    IntPtr h = OpenProcess(0x1000u, false, entry.th32ProcessID);
                    if (h == IntPtr.Zero) continue;
                    long c, e, k, u;
                    if (GetProcessTimes(h, out c, out e, out k, out u)) {
                        DateTime st = DateTime.FromFileTime(c);
                        if (st < earliest) {
                            earliest = st;
                            if (bestHandle != IntPtr.Zero) CloseHandle(bestHandle);
                            bestHandle = h;
                            continue;
                        }
                    } else if (bestHandle == IntPtr.Zero) {
                        bestHandle = h;
                        continue;
                    }
                    CloseHandle(h);
                } while (Process32NextW(snap, ref entry));
                cachedHandle = bestHandle;
                startLocal = earliest == DateTime.MaxValue ? DateTime.MinValue : earliest;
                return anyFound;
            } finally {
                CloseHandle(snap);
            }
        }

        void UpdateDiscordTracker(DiscordLogTracker t, HashSet<string> found)
        {
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            if (String.IsNullOrEmpty(appData)) return;
            string logPath = Path.Combine(appData, t.FolderName, "logs", "renderer_js.log");
            if (!File.Exists(logPath)) {
                ClearHandle(t);
                t.Sharing = false;
                t.Offset = -1;
                t.ProcStartTicks = 0;
                t.ProcStartLocal = DateTime.MinValue;
                return;
            }

            long len;
            long writeTicks;
            try {
                var fi = new FileInfo(logPath);
                len = fi.Length;
                writeTicks = fi.LastWriteTimeUtc.Ticks;
            } catch { return; }

            bool alive = IsHandleAlive(t.ProcHandle);
            if (!alive) {
                ClearHandle(t);
                long nowTicks = Environment.TickCount;
                bool logTouched = writeTicks != t.LastLogWriteTicks;
                if (!logTouched && t.LastProbeTick != 0 && unchecked(nowTicks - t.LastProbeTick) < 10000) {
                    return;
                }
                t.LastProbeTick = nowTicks;
                t.LastLogWriteTicks = writeTicks;
                IntPtr handle;
                DateTime procStart;
                if (!TryFindEarliestProcess(t.ProcessName, out handle, out procStart)) {
                    t.Sharing = false;
                    t.Offset = -1;
                    t.ProcStartTicks = 0;
                    t.ProcStartLocal = DateTime.MinValue;
                    return;
                }
                t.ProcHandle = handle;
                t.ProcStartLocal = procStart;
                long startTicks = procStart.Ticks;
                if (t.ProcStartTicks != 0 && Math.Abs(startTicks - t.ProcStartTicks) > TimeSpan.TicksPerSecond * 5) {
                    t.Sharing = false;
                    t.Offset = -1;
                }
                t.ProcStartTicks = startTicks;
            }

            t.LastLogWriteTicks = writeTicks;
            try {
                if (t.Offset >= 0 && len == t.Offset) {
                    if (t.Sharing) found.Add(t.Label);
                    return;
                }

                DateTime minTime = t.ProcStartLocal == DateTime.MinValue ? DateTime.MinValue : t.ProcStartLocal.AddSeconds(-5);
                bool initial = (t.Offset < 0 || len < t.Offset);
                long readFrom = initial ? Math.Max(0, len - 524288) : t.Offset;
                if (initial) t.Sharing = false;

                long bytesToRead = len - readFrom;
                if (bytesToRead <= 0) {
                    if (t.Sharing) found.Add(t.Label);
                    return;
                }
                byte[] buf = new byte[bytesToRead];
                int got = 0;
                using (var fs = new FileStream(logPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) {
                    if (readFrom > 0) fs.Seek(readFrom, SeekOrigin.Begin);
                    got = fs.Read(buf, 0, buf.Length);
                }
                if (got > 0) {
                    int lastNl = Array.LastIndexOf(buf, (byte)'\n', got - 1);
                    if (lastNl >= 0) {
                        string text = System.Text.Encoding.UTF8.GetString(buf, 0, lastNl + 1);
                        int startIdx = 0;
                        if (initial && readFrom > 0) {
                            int firstNl = text.IndexOf('\n');
                            startIdx = firstNl >= 0 ? (firstNl + 1) : text.Length;
                        }
                        if (startIdx < text.Length) {
                            foreach (string rawLine in text.Substring(startIdx).Split('\n')) {
                                string ln = rawLine.TrimEnd('\r');
                                if (ln.Length > 0) t.Sharing = ApplyDiscordLogLine(t.Sharing, ln, minTime);
                            }
                        }
                        t.Offset = readFrom + lastNl + 1;
                    }
                }
            } catch { }

            if (t.Sharing) found.Add(t.Label);
        }

        static string FriendlyName(string processName)
        {
            if (String.IsNullOrWhiteSpace(processName)) return "Screen share";
            switch (processName.ToLowerInvariant()) {
                case "chrome": return "Chrome";
                case "msedge": return "Edge";
                case "brave": return "Brave";
                case "vivaldi": return "Vivaldi";
                case "opera": return "Opera";
                case "arc": return "Arc";
                case "firefox": return "Firefox";
                case "zen": return "Zen";
                case "floorp": return "Floorp";
                case "librewolf": return "LibreWolf";
                case "discord": case "discordptb": case "discordcanary": return "Discord";
                case "vesktop": return "Vesktop";
                case "legcord": return "Legcord";
                case "zoom": return "Zoom";
                case "ms-teams": case "teams": return "Teams";
                case "slack": return "Slack";
                case "webex": case "atmgr": case "ciscocollabhost": return "Webex";
                case "quickassist": return "Quick Assist";
                case "anydesk": return "AnyDesk";
                case "teamviewer": return "TeamViewer";
                case "parsec": return "Parsec";
                case "rustdesk": return "RustDesk";
                default: return processName;
            }
        }

        // Pure helper so screen-share window heuristics can be unit-tested cleanly.
        public static string MatchWindow(string processName, string className, string title)
        {
            string proc = (processName ?? "").Trim().ToLowerInvariant();
            string cls = (className ?? "").Trim();
            string ttl = (title ?? "").Trim().ToLowerInvariant();

            if (String.Equals(cls, "GraphicsCaptureBorderWindow", StringComparison.OrdinalIgnoreCase))
                return "__BORDER__";

            // Zoom dedicated sharing toolbar window classes
            if (proc == "zoom" && (
                String.Equals(cls, "ZPControlPanelClass", StringComparison.OrdinalIgnoreCase) ||
                String.Equals(cls, "zShareStatusWnd", StringComparison.OrdinalIgnoreCase) ||
                String.Equals(cls, "ConfShareToolbarWnd", StringComparison.OrdinalIgnoreCase)))
                return "Zoom";

            if (ttl.Length == 0) return "";

            // Browsers (Chromium & Gecko WebRTC sharing indicator bars)
            if (proc == "chrome" || proc == "msedge" || proc == "brave" || proc == "vivaldi" ||
                proc == "opera" || proc == "arc" || proc == "chromium" || proc == "thorium" ||
                proc == "electron") {
                if (ttl.Contains("is sharing your screen") || ttl.Contains("is sharing a window") ||
                    ttl.Contains("is sharing a tab") || ttl.Contains("is sharing your entire screen") ||
                    ttl.Contains("sharing this screen"))
                    return FriendlyName(proc);
            }
            if (proc == "firefox" || proc == "zen" || proc == "floorp" || proc == "librewolf") {
                if (ttl.Contains("sharing indicator") || ttl.Contains("is sharing your screen"))
                    return FriendlyName(proc);
            }

            // Meeting, chat & remote-assistance sharing bars
            if (proc == "zoom" && (ttl.Contains("you are screen sharing") || ttl.Contains("zoom sharing")))
                return "Zoom";
            if ((proc == "ms-teams" || proc == "teams") && (ttl.Contains("sharing control bar") || ttl.Contains("presenter toolbar") || ttl.Contains("screen sharing")))
                return "Teams";
            if ((proc == "discord" || proc == "discordptb" || proc == "discordcanary" || proc == "vesktop" || proc == "legcord") &&
                (ttl.Contains("screen share") || ttl.Contains("stream preview") || ttl.Contains("is sharing your screen")))
                return FriendlyName(proc);
            if (proc == "slack" && (ttl.Contains("screen sharing") || ttl.Contains("you are sharing your screen")))
                return "Slack";
            if ((proc == "webex" || proc == "atmgr" || proc == "ciscocollabhost") && (ttl.Contains("you are sharing") || ttl.Contains("sharing control")))
                return "Webex";
            if ((proc == "quickassist" || proc == "anydesk" || proc == "teamviewer" || proc == "parsec" || proc == "rustdesk") &&
                (ttl.Contains("screen sharing") || ttl.Contains("sharing your screen")))
                return FriendlyName(proc);

            return "";
        }

        static bool MayMatchWindow(string cls, string ttl)
        {
            if (String.Equals(cls, "ZPControlPanelClass", StringComparison.OrdinalIgnoreCase) ||
                String.Equals(cls, "zShareStatusWnd", StringComparison.OrdinalIgnoreCase) ||
                String.Equals(cls, "ConfShareToolbarWnd", StringComparison.OrdinalIgnoreCase))
                return true;
            if (ttl.Length == 0) return false;
            return ttl.IndexOf("sharing", StringComparison.OrdinalIgnoreCase) >= 0 ||
                ttl.IndexOf("screen share", StringComparison.OrdinalIgnoreCase) >= 0 ||
                ttl.IndexOf("stream preview", StringComparison.OrdinalIgnoreCase) >= 0 ||
                ttl.IndexOf("presenter toolbar", StringComparison.OrdinalIgnoreCase) >= 0;
        }

        public void ScanOnce()
        {
            var found = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            bool border = false;
            var titleBuf = new System.Text.StringBuilder(256);
            var classBuf = new System.Text.StringBuilder(128);
            var pidCache = new Dictionary<int, string>();

            EnumWindows((hwnd, lParam) => {
                if (!IsWindowVisible(hwnd)) return true;
                classBuf.Length = 0;
                GetClassNameW(hwnd, classBuf, classBuf.Capacity);
                string cls = classBuf.ToString();
                if (String.Equals(cls, "GraphicsCaptureBorderWindow", StringComparison.OrdinalIgnoreCase)) {
                    border = true;
                    return true;
                }
                titleBuf.Length = 0;
                GetWindowTextW(hwnd, titleBuf, titleBuf.Capacity);
                string ttl = titleBuf.ToString();
                if (!MayMatchWindow(cls, ttl)) return true;

                int pid;
                GetWindowThreadProcessId(hwnd, out pid);
                string proc = "";
                if (pid > 0 && !pidCache.TryGetValue(pid, out proc)) {
                    proc = PrivacyMonitor.App(pid);
                    pidCache[pid] = proc;
                }

                string matched = MatchWindow(proc, cls, ttl);
                if (matched == "__BORDER__") border = true;
                else if (matched.Length > 0) found.Add(matched);
                return true;
            }, IntPtr.Zero);

            foreach (var tracker in discordTrackers) {
                UpdateDiscordTracker(tracker, found);
            }

            var sorted = new List<string>(found);
            sorted.Sort(StringComparer.OrdinalIgnoreCase);
            string key = (border ? "1|" : "0|") + String.Join(",", sorted);
            if (key != lastKey) {
                lastKey = key;
                HasCaptureBorder = border;
                Active = sorted.ToArray();
                PrivacyMonitor.Changed.Set();
            }
        }
    }
}
