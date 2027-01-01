using System;
using System.Runtime.InteropServices;
using System.Threading;

public static class YbClipNative {
    [DllImport("user32.dll")]
    public static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] static extern uint SendInput(uint count, INPUT[] input, int size);

    // INPUT's union must also accommodate a native MOUSEINPUT on both x86 and x64.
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
    public static bool Paste(long target, uint sequence, int delayMs) {
        if (target <= 0) return false;
        if (delayMs > 0) Thread.Sleep(Math.Min(1500, delayMs));
        var keys = new [] { Key(17,false), Key(86,false), Key(86,true), Key(17,true) };
        for (int i = 0; i < 40; i++) {
            if (GetClipboardSequenceNumber() != sequence) return false;
            if (GetForegroundWindow().ToInt64() != target) {
                if (i >= 6) return false;
                Thread.Sleep(15);
                continue;
            }
            if (GetAsyncKeyState(13) >= 0 && GetAsyncKeyState(16) >= 0 && GetAsyncKeyState(17) >= 0 && GetAsyncKeyState(18) >= 0 &&
                GetAsyncKeyState(91) >= 0 && GetAsyncKeyState(92) >= 0 && GetAsyncKeyState(86) >= 0)
                return SendInput(4, keys, Marshal.SizeOf(typeof(INPUT))) == 4;
            Thread.Sleep(15);
        }
        return false;
    }
    public static bool Paste(long target, uint sequence) {
        return Paste(target, sequence, 0);
    }
}

// Event-driven clipboard listener (WM_CLIPBOARDUPDATE on HWND_MESSAGE) with automatic
// parent-exit termination so idle clipboard tracking uses 0% CPU and never leaks orphans.
public static class YbClipWatch {
    [StructLayout(LayoutKind.Sequential)]
    struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    struct MSG {
        public IntPtr hwnd;
        public uint message;
        public UIntPtr wParam;
        public IntPtr lParam;
        public uint time;
        public POINT pt;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_BASIC_INFORMATION {
        public IntPtr Reserved1;
        public IntPtr PebBaseAddress;
        public IntPtr Reserved2_0;
        public IntPtr Reserved2_1;
        public IntPtr UniqueProcessId;
        public IntPtr InheritedFromUniqueProcessId;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateWindowExW(uint exStyle, string className, string windowName, uint style,
        int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);

    [DllImport("user32.dll")]
    static extern bool AddClipboardFormatListener(IntPtr hwnd);

    [DllImport("user32.dll")]
    static extern bool RemoveClipboardFormatListener(IntPtr hwnd);

    [DllImport("user32.dll")]
    static extern bool DestroyWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    static extern int GetMessageW(out MSG msg, IntPtr hwnd, uint min, uint max);

    [DllImport("user32.dll")]
    static extern bool TranslateMessage(ref MSG msg);

    [DllImport("user32.dll")]
    static extern IntPtr DispatchMessageW(ref MSG msg);

    [DllImport("ntdll.dll")]
    static extern int NtQueryInformationProcess(IntPtr processHandle, int processInformationClass,
        ref PROCESS_BASIC_INFORMATION processInformation, int processInformationLength, out int returnLength);

    [DllImport("kernel32.dll")]
    static extern IntPtr GetCurrentProcess();

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint desiredAccess, bool inheritHandle, uint processId);

    [DllImport("kernel32.dll")]
    static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);

    static IntPtr _hwnd = IntPtr.Zero;
    static int _parentWatched;

    public static void StartParentWatch() {
        if (Interlocked.Exchange(ref _parentWatched, 1) != 0) return;
        var pbi = new PROCESS_BASIC_INFORMATION();
        int len;
        if (NtQueryInformationProcess(GetCurrentProcess(), 0, ref pbi, Marshal.SizeOf(typeof(PROCESS_BASIC_INFORMATION)), out len) != 0)
            return;
        long ppid = pbi.InheritedFromUniqueProcessId.ToInt64();
        if (ppid <= 0 || ppid > int.MaxValue) return;
        IntPtr handle = OpenProcess(0x00100000u, false, (uint)ppid); // SYNCHRONIZE
        if (handle == IntPtr.Zero) return;
        var watcher = new Thread(() => {
            try {
                if (WaitForSingleObject(handle, 0xFFFFFFFFu) == 0u) Environment.Exit(0);
            } finally {
                CloseHandle(handle);
            }
        }) { IsBackground = true };
        watcher.Start();
    }

    public static bool Init() {
        if (_hwnd != IntPtr.Zero) return true;
        _hwnd = CreateWindowExW(0, "STATIC", "", 0, 0, 0, 0, 0, new IntPtr(-3), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        if (_hwnd == IntPtr.Zero) return false;
        if (!AddClipboardFormatListener(_hwnd)) {
            DestroyWindow(_hwnd);
            _hwnd = IntPtr.Zero;
            return false;
        }
        return true;
    }

    public static long WaitForUpdate(long lastSeq) {
        if (!Init()) return -1;
        long now = (long)YbClipNative.GetClipboardSequenceNumber();
        if (lastSeq >= 0 && now != lastSeq) return now;
        MSG msg;
        while (GetMessageW(out msg, _hwnd, 0, 0) > 0) {
            TranslateMessage(ref msg);
            DispatchMessageW(ref msg);
            if (msg.message == 0x031Du) { // WM_CLIPBOARDUPDATE
                long cur = (long)YbClipNative.GetClipboardSequenceNumber();
                if (cur != lastSeq) return cur;
            }
        }
        return -1;
    }

    public static void Dispose() {
        if (_hwnd != IntPtr.Zero) {
            RemoveClipboardFormatListener(_hwnd);
            DestroyWindow(_hwnd);
            _hwnd = IntPtr.Zero;
        }
    }
}
