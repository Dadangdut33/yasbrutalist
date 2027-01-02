using System;
using System.IO;
using System.Text;
using System.Diagnostics;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// Opt-in Screen Time activity sampling (every 5 s when enabled) and on-demand
// physical cursor sampling for locked hover-reveal desktop photo widgets.
public static partial class YbBackdropDaemon {
    [StructLayout(LayoutKind.Sequential)]
    private struct LastInput { public uint size, tick; }

    [StructLayout(LayoutKind.Sequential)]
    private struct CursorPoint { public int X, Y; }

    [DllImport("user32.dll")]
    private static extern bool GetLastInputInfo(ref LastInput input);

    [DllImport("wtsapi32.dll")]
    private static extern bool WTSQuerySessionInformationW(IntPtr server, int session, int infoClass, out IntPtr data, out int bytes);

    [DllImport("wtsapi32.dll")]
    private static extern void WTSFreeMemory(IntPtr data);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool QueryFullProcessImageNameW(IntPtr hProcess, uint flags, StringBuilder exeName, ref uint size);

    [DllImport("user32.dll")]
    private static extern bool GetPhysicalCursorPos(out CursorPoint point);

    private static bool trackActivity;
    private static bool trackApps = true;
    private static readonly Dictionary<string, string> _friendlyAppCache = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

    // Input-transparent photos cannot receive Qt hover events. Sample only on request.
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
}
