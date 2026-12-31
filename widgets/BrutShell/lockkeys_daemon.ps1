$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Threading;

public static class YbLockKeyWatcher {
    private const int WH_KEYBOARD_LL = 13;
    private const int WM_KEYDOWN = 0x0100;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_KEYUP = 0x0101;
    private const int WM_SYSKEYUP = 0x0105;
    private const uint WM_TIMER = 0x0113;

    private const int VK_CAPITAL = 0x14;
    private const int VK_NUMLOCK = 0x90;
    private const int VK_SCROLL  = 0x91;
    private const int VK_INSERT  = 0x2D;

    private delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct KBDLLHOOKSTRUCT {
        public uint vkCode;
        public uint scanCode;
        public uint flags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MSG {
        public IntPtr hwnd;
        public uint message;
        public UIntPtr wParam;
        public IntPtr lParam;
        public uint time;
        public POINT pt;
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr SetWindowsHookExW(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll")]
    private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern short GetKeyState(int nVirtKey);

    [DllImport("user32.dll")]
    private static extern int GetMessageW(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax);

    [DllImport("user32.dll")]
    private static extern bool TranslateMessage(ref MSG lpMsg);

    [DllImport("user32.dll")]
    private static extern IntPtr DispatchMessageW(ref MSG lpMsg);

    [DllImport("user32.dll")]
    private static extern UIntPtr SetTimer(IntPtr hWnd, UIntPtr nIDEvent, uint uElapse, IntPtr lpTimerFunc);

    [DllImport("user32.dll")]
    private static extern bool KillTimer(IntPtr hWnd, UIntPtr nIDEvent);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr GetModuleHandleW(string lpModuleName);

    private static readonly object _sync = new object();
    private static IntPtr _hook = IntPtr.Zero;
    private static LowLevelKeyboardProc _proc;
    private static UIntPtr _hookTimer = UIntPtr.Zero;
    private static volatile bool _running = true;
    private static bool _caps, _num, _scroll, _ins;

    private static bool IsOn(int vk) { return (GetKeyState(vk) & 1) != 0; }

    private static void EmitLocked(string name, bool on) {
        Console.WriteLine("{\"key\":\"" + name + "\",\"on\":" + (on ? "true" : "false") + "}");
        Console.Out.Flush();
    }

    private static void CheckAll() {
        bool c = IsOn(VK_CAPITAL);
        bool n = IsOn(VK_NUMLOCK);
        bool s = IsOn(VK_SCROLL);
        bool i = IsOn(VK_INSERT);
        lock (_sync) {
            if (c != _caps)   { _caps = c;   EmitLocked("capslock", c); }
            if (n != _num)    { _num = n;    EmitLocked("numlock", n); }
            if (s != _scroll) { _scroll = s; EmitLocked("scrolllock", s); }
            if (i != _ins)    { _ins = i;    EmitLocked("insertKey", i); }
        }
    }

    private static IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (nCode >= 0) {
            int msg = wParam.ToInt32();
            if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN || msg == WM_KEYUP || msg == WM_SYSKEYUP) {
                var info = Marshal.PtrToStructure<KBDLLHOOKSTRUCT>(lParam);
                int vk = (int)info.vkCode;
                if (vk == VK_CAPITAL || vk == VK_NUMLOCK || vk == VK_SCROLL || vk == VK_INSERT) {
                    if (_hookTimer != UIntPtr.Zero) KillTimer(IntPtr.Zero, _hookTimer);
                    _hookTimer = SetTimer(IntPtr.Zero, UIntPtr.Zero, 20, IntPtr.Zero);
                }
            }
        }
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }

    // Background non-GUI poller reads the session toggle state even when an elevated (Admin)
    // foreground window blocks WH_KEYBOARD_LL under Windows UIPI.
    private static void PollLoop() {
        while (_running) {
            Thread.Sleep(80);
            try { CheckAll(); } catch {}
        }
    }

    public static void Run() {
        lock (_sync) {
            _caps = IsOn(VK_CAPITAL);
            _num = IsOn(VK_NUMLOCK);
            _scroll = IsOn(VK_SCROLL);
            _ins = IsOn(VK_INSERT);
            Console.WriteLine("{\"initial\":{\"capslock\":" + (_caps ? 1 : 0) + ",\"numlock\":" + (_num ? 1 : 0)
                + ",\"scrolllock\":" + (_scroll ? 1 : 0) + ",\"insertKey\":" + (_ins ? 1 : 0) + "}}");
            Console.Out.Flush();
        }

        var poller = new Thread(PollLoop);
        poller.IsBackground = true;
        poller.Start();

        _proc = HookCallback;
        _hook = SetWindowsHookExW(WH_KEYBOARD_LL, _proc, GetModuleHandleW(null), 0);
        lock (_sync) {
            Console.WriteLine("{\"ready\":true,\"hooked\":" + (_hook != IntPtr.Zero ? "true" : "false") + ",\"poller\":true}");
            Console.Out.Flush();
        }

        try {
            if (_hook != IntPtr.Zero) {
                MSG msg;
                while (GetMessageW(out msg, IntPtr.Zero, 0, 0) > 0) {
                    if (msg.message == WM_TIMER && msg.wParam == _hookTimer) {
                        KillTimer(IntPtr.Zero, _hookTimer);
                        _hookTimer = UIntPtr.Zero;
                        CheckAll();
                    }
                    TranslateMessage(ref msg);
                    DispatchMessageW(ref msg);
                }
            } else {
                while (_running) Thread.Sleep(500);
            }
        } finally {
            _running = false;
            if (_hookTimer != UIntPtr.Zero) KillTimer(IntPtr.Zero, _hookTimer);
            if (_hook != IntPtr.Zero) UnhookWindowsHookEx(_hook);
        }
    }
}
"@

[YbLockKeyWatcher]::Run()
