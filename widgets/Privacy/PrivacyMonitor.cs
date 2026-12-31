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
        static ScreenshotActivity screenshots;

        public static string App(int pid)
        {
            try { using (var app = Process.GetProcessById(pid)) return app.ProcessName; }
            catch { return "Windows app"; }
        }

        public static void Start(bool watch, string folder)
        {
            Audio.Start();
            Camera.Start();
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
}
