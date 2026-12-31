$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class YbLockKeyWatcher {
    private const int WH_KEYBOARD_LL = 13;
    private const int WM_KEYDOWN = 0x0100;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_KEYUP = 0x0101;
    private const int WM_SYSKEYUP = 0x0105;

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
        public IntPtr wParam;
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
    private static extern uint SetTimer(IntPtr hWnd, IntPtr nIDEvent, uint uElapse, IntPtr lpTimerFunc);

    [DllImport("user32.dll")]
    private static extern bool KillTimer(IntPtr hWnd, IntPtr nIDEvent);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr GetModuleHandleW(string lpModuleName);

    private static IntPtr _hook = IntPtr.Zero;
    private static LowLevelKeyboardProc _proc;
    private static bool _caps, _num, _scroll, _ins;
    private static int _pendingVk = 0;

    private static bool IsOn(int vk) { return (GetKeyState(vk) & 1) != 0; }

    private static void Emit(string name, bool on) {
        Console.WriteLine("{\"key\":\"" + name + "\",\"on\":" + (on ? "true" : "false") + "}");
        Console.Out.Flush();
    }

    private static void CheckKey(int vk) {
        if (vk == VK_CAPITAL) {
            bool cur = IsOn(VK_CAPITAL);
            if (cur != _caps) { _caps = cur; Emit("capslock", cur); }
        } else if (vk == VK_NUMLOCK) {
            bool cur = IsOn(VK_NUMLOCK);
            if (cur != _num) { _num = cur; Emit("numlock", cur); }
        } else if (vk == VK_SCROLL) {
            bool cur = IsOn(VK_SCROLL);
            if (cur != _scroll) { _scroll = cur; Emit("scrolllock", cur); }
        } else if (vk == VK_INSERT) {
            bool cur = IsOn(VK_INSERT);
            if (cur != _ins) { _ins = cur; Emit("insertKey", cur); }
        }
    }

    private static IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (nCode >= 0) {
            int msg = wParam.ToInt32();
            if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN || msg == WM_KEYUP || msg == WM_SYSKEYUP) {
                var info = Marshal.PtrToStructure<KBDLLHOOKSTRUCT>(lParam);
                int vk = (int)info.vkCode;
                if (vk == VK_CAPITAL || vk == VK_NUMLOCK || vk == VK_SCROLL || vk == VK_INSERT) {
                    _pendingVk = vk;
                    SetTimer(IntPtr.Zero, (IntPtr)1, 25, IntPtr.Zero);
                }
            }
        }
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }

    public static void Run() {
        _caps = IsOn(VK_CAPITAL);
        _num = IsOn(VK_NUMLOCK);
        _scroll = IsOn(VK_SCROLL);
        _ins = IsOn(VK_INSERT);
        Console.WriteLine("{\"initial\":{\"capslock\":" + (_caps ? 1 : 0) + ",\"numlock\":" + (_num ? 1 : 0)
            + ",\"scrolllock\":" + (_scroll ? 1 : 0) + ",\"insertKey\":" + (_ins ? 1 : 0) + "}}");
        _proc = HookCallback;
        _hook = SetWindowsHookExW(WH_KEYBOARD_LL, _proc, GetModuleHandleW(null), 0);
        Console.WriteLine("{\"ready\":true,\"hooked\":" + (_hook != IntPtr.Zero ? "true" : "false") + "}");
        Console.Out.Flush();
        if (_hook == IntPtr.Zero) return;
        try {
            MSG msg;
            while (GetMessageW(out msg, IntPtr.Zero, 0, 0) > 0) {
                if (msg.message == 0x0113) { // WM_TIMER
                    KillTimer(IntPtr.Zero, msg.wParam);
                    if (_pendingVk != 0) {
                        int vk = _pendingVk;
                        _pendingVk = 0;
                        CheckKey(vk);
                    }
                }
                TranslateMessage(ref msg);
                DispatchMessageW(ref msg);
            }
        } finally {
            if (_hook != IntPtr.Zero) UnhookWindowsHookEx(_hook);
        }
    }
}
"@

[YbLockKeyWatcher]::Run()
