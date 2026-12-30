param(
    [int]$HideOsd = 0,
    [int]$VolumeKeys = 0,
    [int]$HideToasts = 0
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

public static class YbNativeSuppress {
    [DllImport("user32.dll")]
    private static extern bool RegisterHotKey(IntPtr hwnd, int id, uint modifiers, uint key);

    [DllImport("user32.dll")]
    private static extern bool UnregisterHotKey(IntPtr hwnd, int id);

    public delegate void WinEventDelegate(IntPtr hWinEventHook, uint eventType, IntPtr hwnd, int idObject, int idChild, uint dwEventThread, uint dwmsEventTime);
    public delegate bool EnumProc(IntPtr hwnd, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MSG {
        public IntPtr hwnd;
        public uint message;
        public UIntPtr wParam;
        public IntPtr lParam;
        public uint time;
        public POINT pt;
    }

    [DllImport("user32.dll")]
    public static extern IntPtr SetWinEventHook(uint eventMin, uint eventMax, IntPtr hmodWinEventProc, WinEventDelegate lpfnWinEventProc, uint idProcess, uint idThread, uint dwFlags);

    [DllImport("user32.dll")]
    public static extern bool UnhookWinEvent(IntPtr hWinEventHook);

    [DllImport("user32.dll")]
    public static extern int GetMessage(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassNameW(IntPtr hwnd, StringBuilder sb, int max);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextW(IntPtr hwnd, StringBuilder sb, int max);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string cls, string title);

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hwnd, out RECT r);

    [DllImport("user32.dll")]
    public static extern bool IsWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hwnd, int nCmdShow);

    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int val, int size);

    private static bool _hideOsd;
    private static bool _hideToasts;
    private static readonly HashSet<IntPtr> _cloaked = new HashSet<IntPtr>();
    private static readonly Dictionary<uint, string> _procCache = new Dictionary<uint, string>();

    private static string GetProcName(IntPtr hwnd) {
        uint pid;
        GetWindowThreadProcessId(hwnd, out pid);
        if (pid == 0) return "";
        string cached;
        if (_procCache.TryGetValue(pid, out cached)) return cached;
        string name = "";
        try { name = Process.GetProcessById((int)pid).ProcessName; } catch {}
        if (_procCache.Count > 128) _procCache.Clear();
        _procCache[pid] = name;
        return name;
    }

    private static void SuppressWindow(IntPtr hwnd, bool alsoHide) {
        int cloak = 1;
        DwmSetWindowAttribute(hwnd, 13, ref cloak, 4); // DWMWA_CLOAK
        if (alsoHide) ShowWindow(hwnd, 0);             // SW_HIDE
        _cloaked.Add(hwnd);
    }

    private static void Inspect(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero || !IsWindowVisible(hwnd)) return;
        var clsBuf = new StringBuilder(128);
        GetClassNameW(hwnd, clsBuf, 128);
        string cls = clsBuf.ToString();

        var txtBuf = new StringBuilder(128);
        GetWindowTextW(hwnd, txtBuf, 128);
        string title = txtBuf.ToString();

        // 1. Original Windows Volume/Brightness/Media OSD
        if (_hideOsd) {
            // Windows 10 legacy volume/media OSD
            if (cls == "NativeHWNDHost" && FindWindowExW(hwnd, IntPtr.Zero, "DirectUIHWND", null) != IntPtr.Zero) {
                SuppressWindow(hwnd, true);
                return;
            }
            // Windows 11 Hardware Confirmator / XamlExplorerHostIslandWindow compact flyout
            if (cls == "XamlExplorerHostIslandWindow" || cls == "Windows.UI.Core.CoreWindow") {
                string proc = GetProcName(hwnd);
                bool isShellHost = proc.Equals("ShellExperienceHost", StringComparison.OrdinalIgnoreCase)
                    || proc.Equals("ShellHost", StringComparison.OrdinalIgnoreCase)
                    || proc.Equals("explorer", StringComparison.OrdinalIgnoreCase);
                if (isShellHost) {
                    if (title.Equals("HardwareConfirmator", StringComparison.OrdinalIgnoreCase)) {
                        SuppressWindow(hwnd, true);
                        return;
                    }
                    // Compact bottom-center Win11 hardware OSD flyout (never Start Menu / Quick Settings / Task Switcher)
                    if (cls == "XamlExplorerHostIslandWindow" && string.IsNullOrEmpty(title)) {
                        RECT r;
                        if (GetWindowRect(hwnd, out r)) {
                            int w = r.Right - r.Left;
                            int h = r.Bottom - r.Top;
                            if (w >= 140 && w <= 380 && h >= 40 && h <= 140) {
                                SuppressWindow(hwnd, true);
                                return;
                            }
                        }
                    }
                }
            }
        }

        // 2. Original Windows Notification Toast popup (preserves NotificationCenter delivery!)
        if (_hideToasts && cls == "Windows.UI.Core.CoreWindow") {
            string proc = GetProcName(hwnd);
            if (proc.Equals("ShellExperienceHost", StringComparison.OrdinalIgnoreCase)
                || proc.Equals("ShellHost", StringComparison.OrdinalIgnoreCase)) {
                if (title.IndexOf("New notification", StringComparison.OrdinalIgnoreCase) >= 0) {
                    SuppressWindow(hwnd, true);
                    return;
                }
            }
        }
    }

    private static void RestoreAll() {
        int uncloak = 0;
        foreach (var hwnd in _cloaked) {
            if (IsWindow(hwnd)) {
                DwmSetWindowAttribute(hwnd, 13, ref uncloak, 4);
            }
        }
        _cloaked.Clear();
    }

    public static void Run(bool hideOsd, bool hideToasts, int volumeOwner) {
        _hideOsd = hideOsd;
        _hideToasts = hideToasts;
        if (!_hideOsd && !_hideToasts) return;

        // Initial scan for any currently visible native OSD/toast
        EnumWindows((h, l) => { Inspect(h); return true; }, IntPtr.Zero);

        WinEventDelegate cb = (hook, evt, hwnd, idObj, idChild, thread, time) => {
            if (idObj == 0 && hwnd != IntPtr.Zero) Inspect(hwnd);
        };
        // EVENT_OBJECT_SHOW (0x8002), EVENT_OBJECT_LOCATIONCHANGE (0x800B)
        IntPtr hShow = SetWinEventHook(0x8002, 0x8002, IntPtr.Zero, cb, 0, 0, 0x0000);
        IntPtr hLoc = SetWinEventHook(0x800B, 0x800B, IntPtr.Zero, cb, 0, 0, 0x0000);
        // Route unmodified hardware volume keys directly to Yasb.AudioOutput.
        // Do not claim a key already owned by another app. Keep the flyout
        // watcher for that case and for devices which bypass WM_HOTKEY.
        var registered = new List<int>();
        Process owner = null;
        try {
            if (_hideOsd && volumeOwner > 0) {
                owner = Process.GetProcessById(volumeOwner);
                owner.Exited += (s, e) => Environment.Exit(0);
                owner.EnableRaisingEvents = true;
                for (int key = 0xAD; key <= 0xAF; ++key) {
                    if (RegisterHotKey(IntPtr.Zero, key, 0, (uint)key)) registered.Add(key);
                }
            }
            Console.WriteLine("{\"ready\":true,\"volumeKeys\":" + registered.Count + "}");
            Console.Out.Flush();
            MSG msg;
            while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0) {
                if (msg.message != 0x0312) continue;
                int key = (int)msg.wParam;
                if (!registered.Contains(key)) continue;
                Console.WriteLine(key == 0xAD ? "mute" : key == 0xAE ? "down" : "up");
                Console.Out.Flush();
            }
        } finally {
            foreach (var key in registered) UnregisterHotKey(IntPtr.Zero, key);
            if (owner != null) owner.Dispose();
            if (hShow != IntPtr.Zero) UnhookWinEvent(hShow);
            if (hLoc != IntPtr.Zero) UnhookWinEvent(hLoc);
            RestoreAll();
            GC.KeepAlive(cb);
        }
    }
}
"@

$ownerId = 0
if ($VolumeKeys) {
    $ownerId = (Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId
}
[YbNativeSuppress]::Run($HideOsd -ne 0, $HideToasts -ne 0, [int]$ownerId)
