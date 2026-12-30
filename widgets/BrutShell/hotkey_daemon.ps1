param(
    [string]$Spec = '',
    [string]$BlockSpec = '',
    [ValidateSet('cursor', 'active', 'primary')][string]$ScreenMode = 'cursor'
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Threading;
using System.Diagnostics;
using System.Runtime.InteropServices;

public static class YbHotkeyDaemon {
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MSG {
        public IntPtr hwnd;
        public uint message;
        public UIntPtr wParam;
        public IntPtr lParam;
        public uint time;
        public POINT pt;
    }

    public delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool UnregisterHotKey(IntPtr hWnd, int id);

    [DllImport("user32.dll")]
    public static extern int GetMessage(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax);

    [DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern IntPtr SetWindowsHookExW(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll")]
    public static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);

    [DllImport("user32.dll")]
    public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr GetModuleHandleW(string lpModuleName);

    private static readonly Dictionary<string, uint> KeyMap = new Dictionary<string, uint>(StringComparer.OrdinalIgnoreCase) {
        { "space", 0x20 }, { "tab", 0x09 }, { "enter", 0x0D }, { "return", 0x0D },
        { "esc", 0x1B }, { "escape", 0x1B }, { "backspace", 0x08 }, { "del", 0x2E }, { "delete", 0x2E },
        { "insert", 0x2D }, { "home", 0x24 }, { "end", 0x23 }, { "pageup", 0x21 }, { "pagedown", 0x22 },
        { "up", 0x26 }, { "down", 0x28 }, { "left", 0x25 }, { "right", 0x27 },
        { "backslash", 0xDC }, { "\\", 0xDC },
        { "slash", 0xBF }, { "/", 0xBF },
        { "minus", 0xBD }, { "-", 0xBD },
        { "equal", 0xBB }, { "=", 0xBB }, { "plus", 0xBB },
        { "grave", 0xC0 }, { "`", 0xC0 }, { "tilde", 0xC0 },
        { "bracketleft", 0xDB }, { "[", 0xDB },
        { "bracketright", 0xDD }, { "]", 0xDD },
        { "semicolon", 0xBA }, { ";", 0xBA },
        { "apostrophe", 0xDE }, { "'", 0xDE },
        { "comma", 0xBC }, { ",", 0xBC },
        { "period", 0xBE }, { ".", 0xBE }
    };

    private static IntPtr _hook = IntPtr.Zero;
    private static LowLevelKeyboardProc _hookProc = null;
    private static string _screenMode = "cursor";
    private static readonly Dictionary<uint, string> _hookActions = new Dictionary<uint, string>();
    private static readonly HashSet<uint> _blockedCombos = new HashSet<uint>();
    private static readonly HashSet<uint> _heldVks = new HashSet<uint>();
    private static readonly HashSet<uint> _passedVks = new HashSet<uint>();
    private static readonly HashSet<uint> _triggerVks = new HashSet<uint>();
    // Left and right modifiers occupy separate nibbles with the MOD_* bit order.
    private static uint _modifiers;
    private static readonly uint[] ModifierKeys = { 0xA4, 0xA2, 0xA0, 0x5B, 0xA5, 0xA3, 0xA1, 0x5C };

    private static readonly BlockingCollection<string> _pending = new BlockingCollection<string>();

    private static bool ParseCombo(string combo, out uint mods, out uint vk) {
        mods = 0x4000; // MOD_NOREPEAT
        vk = 0;
        if (string.IsNullOrWhiteSpace(combo)) return false;
        var parts = combo.Split('+');
        foreach (var raw in parts) {
            var p = raw.Trim().ToLowerInvariant();
            if (string.IsNullOrEmpty(p)) continue;
            if (p == "alt") { mods |= 0x0001; continue; }
            if (p == "ctrl" || p == "control") { mods |= 0x0002; continue; }
            if (p == "shift") { mods |= 0x0004; continue; }
            if (p == "win" || p == "meta" || p == "super") { mods |= 0x0008; continue; }
            if (p.Length == 1) {
                char c = char.ToUpperInvariant(p[0]);
                if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) { vk = (uint)c; continue; }
            }
            if (p.StartsWith("f") && p.Length >= 2 && p.Length <= 3) {
                int fn;
                if (int.TryParse(p.Substring(1), out fn) && fn >= 1 && fn <= 24) {
                    vk = (uint)(0x70 + fn - 1);
                    continue;
                }
            }
            uint mapped;
            if (KeyMap.TryGetValue(p, out mapped)) { vk = mapped; continue; }
        }
        return vk != 0;
    }

    private static uint ComboKey(uint mods, uint vk) {
        return ((mods & 0x000Fu) << 16) | (vk & 0xFFFFu);
    }

    // Windows calls the hook before updating asynchronous key state. Track
    // modifier transitions in order, including when a game captures Win.
    private static bool UpdateModifier(uint vk, bool down) {
        int index = Array.IndexOf(ModifierKeys, vk);
        if (index < 0) return false;
        uint bit = 1u << index;
        if (down) _modifiers |= bit;
        else _modifiers &= ~bit;
        return true;
    }

    private static void SuppressStartMenu() {
        // Inject harmless unassigned virtual key 0xFF so releasing Win after an intercepted Win+* combo
        // does not cause Explorer to pop open the Start menu.
        keybd_event(0xFF, 0, 0, UIntPtr.Zero);
        keybd_event(0xFF, 0, 2, UIntPtr.Zero);
    }

    private static void EmitAction(string act) {
        int px = 0, py = 0;
        bool hasPt = false;
        if (_screenMode == "active") {
            IntPtr fg = GetForegroundWindow();
            RECT r;
            if (fg != IntPtr.Zero && GetWindowRect(fg, out r)) {
                px = (r.Left + r.Right) / 2;
                py = (r.Top + r.Bottom) / 2;
                hasPt = true;
            }
        }
        if (!hasPt && _screenMode != "primary") {
            POINT pt;
            if (GetCursorPos(out pt)) {
                px = pt.X;
                py = pt.Y;
                hasPt = true;
            }
        }
        Console.WriteLine("{\"action\":\"" + act.Replace("\"", "") + "\",\"hasPt\":" + (hasPt ? "true" : "false") + ",\"x\":" + px + ",\"y\":" + py + "}");
        Console.Out.Flush();
    }

    // Consume the entire press, including repeats after a modifier is released.
    // Only the first down may fire an action or mask the Start menu.
    public static bool MatchKey(uint vk, bool down, out string action, out bool maskWin) {
        action = null;
        maskWin = false;
        if (UpdateModifier(vk, down) || !_triggerVks.Contains(vk)) return false;
        if (!down) {
            _passedVks.Remove(vk);
            return _heldVks.Remove(vk);
        }
        if (_heldVks.Contains(vk)) return true;
        // A game may already be using W for movement when Win is pressed.
        // Never turn a repeat into a new shortcut or swallow its matching up.
        if (_passedVks.Contains(vk)) return false;
        uint mods = (_modifiers | (_modifiers >> 4)) & 15u;
        uint ck = ComboKey(mods, vk);
        if (!_hookActions.TryGetValue(ck, out action) && !_blockedCombos.Contains(ck)) {
            _passedVks.Add(vk);
            return false;
        }
        _heldVks.Add(vk);
        maskWin = (mods & 0x0008u) != 0;
        return true;
    }

    private static IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (nCode >= 0) {
            int msg = wParam.ToInt32();
            bool down = msg == 0x0100 || msg == 0x0104;
            // Read only vkCode and flags. Ignore synthetic input, including the Start mask.
            if ((down || msg == 0x0101 || msg == 0x0105) && (Marshal.ReadInt32(lParam, 8) & 0x10) == 0) {
                uint vk = (uint)Marshal.ReadInt32(lParam);
                string action;
                bool maskWin;
                if (MatchKey(vk, down, out action, out maskWin)) {
                    if (maskWin) SuppressStartMenu();
                    if (action != null) _pending.Add(action);
                    return (IntPtr)1;
                }
            }
        }
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }

    public static Dictionary<int, string> Configure(string[] entries, string[] blocks) {
        _hookActions.Clear();
        _blockedCombos.Clear();
        _heldVks.Clear();
        _passedVks.Clear();
        _triggerVks.Clear();
        _modifiers = 0;
        foreach (var blk in blocks) {
            uint mods, vk;
            if (!ParseCombo(blk, out mods, out vk)) continue;
            _blockedCombos.Add(ComboKey(mods, vk));
            _triggerVks.Add(vk);
        }

        var actions = new Dictionary<int, string>();
        int nextId = 1;
        foreach (var entry in entries) {
            int sep = entry.IndexOf('=');
            if (sep <= 0) continue;
            string action = entry.Substring(0, sep).Trim();
            string combo = entry.Substring(sep + 1).Trim();
            uint mods, vk;
            if (!ParseCombo(combo, out mods, out vk)) continue;
            // Explicitly blocked shortcuts must be consumed before Windows handles
            // them, even if RegisterHotKey would succeed. Use just one delivery path.
            uint ck = ComboKey(mods, vk);
            if (!_blockedCombos.Contains(ck) && RegisterHotKey(IntPtr.Zero, nextId, mods, vk)) {
                actions[nextId] = action;
                nextId++;
            } else {
                _hookActions[ck] = action;
                _triggerVks.Add(vk);
            }
        }
        return actions;
    }

    // These events exist only for the exact Win+V -> Clipboard+ binding. The
    // optional elevated listener can signal a press, never supply a command.
    private static int StartClipboardChannel() {
        string action;
        uint key = ComboKey(8, 0x56);
        if (!_blockedCombos.Contains(key) || !_hookActions.TryGetValue(key, out action)
                || action != "clipboardPlus") return 0;
        int pid = Process.GetCurrentProcess().Id;
        string name = @"Local\Yasbrutalist.WinV." + pid;
        var active = new EventWaitHandle(false, EventResetMode.ManualReset, name+".Active");
        var stop = new EventWaitHandle(false, EventResetMode.ManualReset, name+".Stop");
        var pressed = new EventWaitHandle(false, EventResetMode.AutoReset, name+".Pressed");
        var listener = new Thread(() => {
            bool running = false;
            var signals = new WaitHandle[]{pressed,active};
            while (true) {
                bool press = running ? pressed.WaitOne(500) : WaitHandle.WaitAny(signals) == 0;
                bool now = active.WaitOne(0);
                if (now != running) {
                    running = now;
                    Console.WriteLine("{\"clipboardAdmin\":" + (running ? "true" : "false") + "}");
                    Console.Out.Flush();
                }
                if (press && running) _pending.Add("clipboardPlus");
                GC.KeepAlive(stop);
            }
        });
        listener.IsBackground = true;
        listener.Start();
        return pid;
    }

    public static void Run(string[] entries, string[] blocks, string screenMode) {
        _screenMode = string.IsNullOrEmpty(screenMode) ? "cursor" : screenMode;
        var actions = Configure(entries, blocks);
        // Slow output or window queries must never stall the keyboard callback.
        var writer = new Thread(() => {
            foreach (var action in _pending.GetConsumingEnumerable()) EmitAction(action);
        });
        writer.IsBackground = true;
        writer.Start();
        int hookError = 0;
        bool needHook = _hookActions.Count > 0 || _blockedCombos.Count > 0;
        if (needHook) {
            foreach (uint vk in ModifierKeys)
                UpdateModifier(vk, (GetAsyncKeyState((int)vk) & 0x8000) != 0);
            _hookProc = new LowLevelKeyboardProc(HookCallback);
            IntPtr hMod = GetModuleHandleW(null);
            _hook = SetWindowsHookExW(13 /* WH_KEYBOARD_LL */, _hookProc, hMod, 0);
            if (_hook == IntPtr.Zero) hookError = Marshal.GetLastWin32Error();
        }

        int clipboardOwner = StartClipboardChannel();
        Console.WriteLine("{\"ready\":true,\"clipboardOwner\":" + clipboardOwner + ",\"count\":" + actions.Count + ",\"hooked\":" + _hookActions.Count + ",\"blocked\":" + _blockedCombos.Count + ",\"hookError\":" + hookError + ",\"hookActive\":" + (_hook != IntPtr.Zero ? "true" : "false") + "}");
        Console.Out.Flush();
        if (actions.Count == 0 && _hook == IntPtr.Zero) return;

        try {
            MSG msg;
            while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0) {
                if (msg.message == 0x0312) { // WM_HOTKEY
                    int id = (int)msg.wParam;
                    string act;
                    if (actions.TryGetValue(id, out act)) {
                        _pending.Add(act);
                    }
                }
            }
        } finally {
            if (_hook != IntPtr.Zero) {
                UnhookWindowsHookEx(_hook);
                _hook = IntPtr.Zero;
            }
            foreach (var id in actions.Keys) {
                UnregisterHotKey(IntPtr.Zero, id);
            }
        }
    }
}
'@

$entries = @($Spec -split ';' | Where-Object { $_ -and $_.Contains('=') })
$blocks = @($BlockSpec -split ';' | Where-Object { $_ -and $_.Trim() -ne '' })
[YbHotkeyDaemon]::Run($entries, $blocks, $ScreenMode)
