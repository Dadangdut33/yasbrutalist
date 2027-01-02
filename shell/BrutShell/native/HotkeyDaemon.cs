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
    private static extern bool AllowSetForegroundWindow(uint processId);
    public static uint ShellProcessId;

    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out int pid);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint rights, bool inherit, int pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr processHandle, int processInformationClass,
        ref PROCESS_BASIC_INFORMATION processInformation, int processInformationLength, out int returnLength);
    [DllImport("advapi32.dll")] static extern bool OpenProcessToken(IntPtr p, uint rights, out IntPtr token);
    [DllImport("advapi32.dll")] static extern bool GetTokenInformation(IntPtr t, int kind, out int value, int size, out int read);

    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_BASIC_INFORMATION {
        public IntPtr Reserved1;
        public IntPtr PebBaseAddress;
        public IntPtr Reserved2_0;
        public IntPtr Reserved2_1;
        public IntPtr UniqueProcessId;
        public IntPtr InheritedFromUniqueProcessId;
    }

    static int _parentWatched;
    static void StartParentWatch() {
        if (Interlocked.Exchange(ref _parentWatched, 1) != 0) return;
        var pbi = new PROCESS_BASIC_INFORMATION();
        int len;
        if (NtQueryInformationProcess(GetCurrentProcess(), 0, ref pbi, Marshal.SizeOf(typeof(PROCESS_BASIC_INFORMATION)), out len) != 0)
            return;
        long ppid = pbi.InheritedFromUniqueProcessId.ToInt64();
        if (ppid <= 0 || ppid > int.MaxValue) return;
        IntPtr handle = OpenProcess(0x00100000u, false, (int)ppid); // SYNCHRONIZE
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

    static bool IsElevated(IntPtr window) {
        int pid, elevated, read;
        if (GetWindowThreadProcessId(window, out pid) == 0) return false;
        IntPtr process = OpenProcess(0x1000, false, pid);
        if (process == IntPtr.Zero) return false;
        IntPtr token = IntPtr.Zero;
        try {
            return OpenProcessToken(process, 8, out token) &&
                GetTokenInformation(token, 20, out elevated, 4, out read) && elevated != 0;
        } finally {
            if (token != IntPtr.Zero) CloseHandle(token);
            CloseHandle(process);
        }
    }

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextW(IntPtr hWnd, System.Text.StringBuilder text, int maxCount);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassNameW(IntPtr hWnd, System.Text.StringBuilder text, int maxCount);

    [DllImport("user32.dll")]
    public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

    public delegate void WinEventProc(IntPtr hWinEventHook, uint eventType, IntPtr hwnd, int idObject, int idChild, uint dwEventThread, uint dwmsEventTime);

    [DllImport("user32.dll")]
    public static extern IntPtr SetWinEventHook(uint eventMin, uint eventMax, IntPtr hmodWinEventProc, WinEventProc lpfnWinEventProc, uint idProcess, uint idThread, uint dwFlags);

    [DllImport("user32.dll")]
    public static extern bool UnhookWinEvent(IntPtr hWinEventHook);

    [DllImport("user32.dll")]
    public static extern bool TranslateMessage(ref MSG lpMsg);

    [DllImport("user32.dll")]
    public static extern IntPtr DispatchMessage(ref MSG lpMsg);

    [DllImport("user32.dll")]
    private static extern bool PostThreadMessageW(uint idThread, uint msg, UIntPtr wParam, IntPtr lParam);

    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    static string EscapeJson(string s) {
        if (string.IsNullOrEmpty(s)) return "";
        var sb = new System.Text.StringBuilder(s.Length + 4);
        foreach (char c in s) {
            if (c == '\\') sb.Append("\\\\");
            else if (c == '"') sb.Append("\\\"");
            else if (c == '\r') sb.Append("\\r");
            else if (c == '\n') sb.Append("\\n");
            else if (c == '\t') sb.Append("\\t");
            else if (c >= ' ') sb.Append(c);
        }
        return sb.ToString();
    }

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
    private static uint _hookThreadId = 0;
    private static Thread _hookThread = null;
    private static string _screenMode = "cursor";
    private static readonly Dictionary<uint, string> _hookActions = new Dictionary<uint, string>();
    private static readonly HashSet<uint> _blockedCombos = new HashSet<uint>();
    private static readonly HashSet<uint> _heldVks = new HashSet<uint>();
    private static readonly HashSet<uint> _passedVks = new HashSet<uint>();
    private static readonly Dictionary<uint, int> _heldLastTick = new Dictionary<uint, int>();
    private static readonly Dictionary<uint, int> _passedLastTick = new Dictionary<uint, int>();
    private static readonly HashSet<uint> _triggerVks = new HashSet<uint>();
    // Left and right modifiers occupy separate nibbles with the MOD_* bit order.
    private static uint _modifiers;
    private static readonly int[] _modLastTick = new int[8];
    private static readonly uint[] ModifierKeys = { 0xA4, 0xA2, 0xA0, 0x5B, 0xA5, 0xA3, 0xA1, 0x5C };
    private static int _fgIsElevated = 0;
    private static int _resetHookState = 0;
    private const int StaleModifierMs = 1500;
    private const int StaleTriggerMs = 2500;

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
    // modifier transitions in order, including when a game or another hook captures Win.
    private static bool UpdateModifier(uint vk, bool down, int nowTick) {
        int index = Array.IndexOf(ModifierKeys, vk);
        if (index < 0) return false;
        uint bit = 1u << index;
        if (down) {
            _modifiers |= bit;
            // Refresh timestamp on both initial press and hardware auto-repeat.
            _modLastTick[index] = nowTick;
        } else {
            _modifiers &= ~bit;
        }
        return true;
    }

    private static uint ReadOsModifiers() {
        uint live = 0;
        for (int i = 0; i < ModifierKeys.Length; i++) {
            if ((GetAsyncKeyState((int)ModifierKeys[i]) & 0x8000) != 0) live |= (1u << i);
        }
        return live;
    }

    private static void ClearHookKeyState() {
        _modifiers = 0;
        _heldVks.Clear();
        _passedVks.Clear();
        _heldLastTick.Clear();
        _passedLastTick.Clear();
    }

    public static void RequestHookStateReset() {
        Interlocked.Exchange(ref _resetHookState, 1);
    }

    // Reconcile genuinely abandoned modifier/trigger state without ever touching
    // live held modifiers (< StaleModifierMs since last press/repeat) or using
    // GetAsyncKeyState on consumed trigger keys (which Windows never marks down).
    public static void ReconcileState(uint vk, bool down, Func<uint> readOsModifiers, int nowTick) {
        if (Interlocked.Exchange(ref _resetHookState, 0) != 0) {
            ClearHookKeyState();
            return;
        }
        if (!down) return;
        if (_modifiers != 0) {
            bool anyExpired = false;
            for (int i = 0; i < ModifierKeys.Length; i++) {
                uint bit = 1u << i;
                if ((_modifiers & bit) != 0 && unchecked(nowTick - _modLastTick[i]) >= StaleModifierMs) {
                    anyExpired = true;
                    break;
                }
            }
            if (anyExpired && Volatile.Read(ref _fgIsElevated) == 0 && readOsModifiers != null) {
                uint liveModifiers = readOsModifiers();
                for (int i = 0; i < ModifierKeys.Length; i++) {
                    uint bit = 1u << i;
                    if ((_modifiers & bit) != 0 && (liveModifiers & bit) == 0 && unchecked(nowTick - _modLastTick[i]) >= StaleModifierMs) {
                        _modifiers &= ~bit;
                    }
                }
            }
        }
        int lastHeld;
        if (_heldVks.Contains(vk) && _heldLastTick.TryGetValue(vk, out lastHeld) && unchecked(nowTick - lastHeld) >= StaleTriggerMs) {
            _heldVks.Remove(vk);
            _heldLastTick.Remove(vk);
        }
        int lastPassed;
        if (_passedVks.Contains(vk) && _passedLastTick.TryGetValue(vk, out lastPassed) && unchecked(nowTick - lastPassed) >= StaleTriggerMs) {
            _passedVks.Remove(vk);
            _passedLastTick.Remove(vk);
        }
    }

    private static void SuppressStartMenu() {
        // Inject harmless unassigned virtual key 0xFF so releasing Win after an intercepted Win+* combo
        // does not cause Explorer to pop open the Start menu.
        keybd_event(0xFF, 0, 0, UIntPtr.Zero);
        keybd_event(0xFF, 0, 2, UIntPtr.Zero);
    }

    private static void EmitAction(string act, IntPtr adminWindow = default(IntPtr), int adminPid = 0, string adminApp = "") {
        int px = 0, py = 0;
        bool hasPt = false;
        bool review = adminWindow != IntPtr.Zero;
        if (review || _screenMode == "active") {
            IntPtr fg = review ? adminWindow : GetForegroundWindow();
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
        if (review) {
            Console.WriteLine("{\"needsAdmin\":\"" + EscapeJson(act) + "\",\"adminPid\":" + adminPid + ",\"adminApp\":\"" + EscapeJson(adminApp) + "\",\"hasPt\":" + (hasPt ? "true" : "false") + ",\"x\":" + px + ",\"y\":" + py + "}");
        } else {
            // A cold first open may spend time loading QML. Remember the target before that.
            long target = act == "clipboardPlus" ? GetForegroundWindow().ToInt64() : 0;
            // When Windows grants the hotkey recipient activation rights, pass them
            // to our parent, which owns the actual Qt window.
            if (ShellProcessId != 0 && (act == "clipboardPlus" || act == "wallpapers" || act == "launcher"))
                AllowSetForegroundWindow(ShellProcessId);
            Console.WriteLine("{\"action\":\"" + EscapeJson(act) + "\",\"target\":" + target + ",\"hasPt\":" + (hasPt ? "true" : "false") + ",\"x\":" + px + ",\"y\":" + py + "}");
        }
        Console.Out.Flush();
    }

    // Consume the entire press, including repeats after a modifier is released.
    // Only the first down may fire an action or mask the Start menu.
    public static bool MatchKey(uint vk, bool down, out string action, out bool maskWin) {
        return MatchKey(vk, down, Environment.TickCount, out action, out maskWin);
    }

    public static bool MatchKey(uint vk, bool down, int nowTick, out string action, out bool maskWin) {
        action = null;
        maskWin = false;
        if (UpdateModifier(vk, down, nowTick) || !_triggerVks.Contains(vk)) return false;
        if (!down) {
            _passedVks.Remove(vk);
            _passedLastTick.Remove(vk);
            _heldLastTick.Remove(vk);
            return _heldVks.Remove(vk);
        }
        if (_heldVks.Contains(vk)) {
            _heldLastTick[vk] = nowTick;
            return true;
        }
        // A game may already be using W for movement when Win is pressed.
        // Never turn a repeat into a new shortcut or swallow its matching up.
        if (_passedVks.Contains(vk)) {
            _passedLastTick[vk] = nowTick;
            return false;
        }
        uint mods = (_modifiers | (_modifiers >> 4)) & 15u;
        uint ck = ComboKey(mods, vk);
        if (!_hookActions.TryGetValue(ck, out action) && !_blockedCombos.Contains(ck)) {
            _passedVks.Add(vk);
            _passedLastTick[vk] = nowTick;
            return false;
        }
        _heldVks.Add(vk);
        _heldLastTick[vk] = nowTick;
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
                int nowTick = Environment.TickCount;
                if (Interlocked.Exchange(ref _resetHookState, 0) != 0) {
                    ClearHookKeyState();
                } else if (down && _triggerVks.Contains(vk)) {
                    ReconcileState(vk, true, ReadOsModifiers, nowTick);
                }
                string action;
                bool maskWin;
                if (MatchKey(vk, down, nowTick, out action, out maskWin)) {
                    if (maskWin) SuppressStartMenu();
                    if (action != null) {
                        // Keep token queries and IPC outside the hook callback.
                        IntPtr window = GetForegroundWindow();
                        ThreadPool.QueueUserWorkItem(_ => {
                            if (!_ignoreAdminPrompts && _adminKeys.ContainsValue(action) && IsElevated(window)) RequestHelper(window, action);
                            else _pending.Add(action);
                        });
                    }
                    return (IntPtr)1;
                }
            }
        }
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }

    public static Dictionary<int, string> Configure(string[] entries, string[] blocks) {
        _hookActions.Clear();
        _adminKeys.Clear();
        _blockedCombos.Clear();
        ClearHookKeyState();
        _triggerVks.Clear();
        Interlocked.Exchange(ref _resetHookState, 0);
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

    // RegisterHotKey already delivers ordinary bindings, including from admin
    // windows. Only shortcuts needing interception use the optional helper.
    static readonly Dictionary<uint,string> _adminKeys = new Dictionary<uint,string>();
    static EventWaitHandle active;
    static readonly object reviewLock = new object();
    static readonly Stopwatch reviewAge = new Stopwatch();
    static readonly HashSet<string> ShellClasses = new HashSet<string>(StringComparer.OrdinalIgnoreCase) {
        "Shell_TrayWnd", "Shell_SecondaryTrayWnd", "Progman", "WorkerW",
        "TaskListThumbnailWnd", "MultitaskingViewFrame", "XamlExplorerHostIslandWindow",
        "Windows.UI.Core.CoreWindow"
    };

    static string WindowLabel(IntPtr window, int pid) {
        var sb = new System.Text.StringBuilder(256);
        if (GetWindowTextW(window, sb, sb.Capacity) > 0) {
            string title = sb.ToString().Trim();
            if (title.Length > 0) return title;
        }
        try { return Process.GetProcessById(pid).ProcessName; } catch { return ""; }
    }

    static bool IsUserAppWindow(IntPtr window, out int pid, out string label) {
        pid = 0;
        label = "";
        if (window == IntPtr.Zero || !IsWindowVisible(window)) return false;
        if (GetWindowThreadProcessId(window, out pid) == 0 || pid == 0 || pid == Process.GetCurrentProcess().Id) return false;
        var cls = new System.Text.StringBuilder(128);
        if (GetClassNameW(window, cls, cls.Capacity) > 0 && ShellClasses.Contains(cls.ToString())) return false;
        RECT r;
        if (!GetWindowRect(window, out r) || (r.Right - r.Left) < 160 || (r.Bottom - r.Top) < 120) return false;
        try {
            string proc = Process.GetProcessById(pid).ProcessName;
            if (proc.Equals("yasb", StringComparison.OrdinalIgnoreCase) || proc.Equals("explorer", StringComparison.OrdinalIgnoreCase))
                return false;
        } catch { return false; }
        label = WindowLabel(window, pid);
        return true;
    }

    // Windows UIPI prevents a medium-integrity process from reading keystrokes
    // (GetAsyncKeyState returns 0 and WH_KEYBOARD_LL is skipped) while an elevated
    // window has focus. Subscribe to foreground/switch/restore/desktop-switch WinEvents
    // out-of-context so there is zero polling and zero CPU usage while idling or playing a game.
    static IntPtr _winEventHook = IntPtr.Zero;
    static IntPtr _winSwitchHook = IntPtr.Zero;
    static IntPtr _winDesktopHook = IntPtr.Zero;
    static WinEventProc _winEventProc = null;
    static System.Threading.Timer _fgTimer = null;
    static IntPtr _lastCheckedFg = IntPtr.Zero;
    static bool _ignoreAdminPrompts = false;

    static void OnForegroundEvent(IntPtr hook, uint eventType, IntPtr hwnd, int idObject, int idChild, uint thread, uint time) {
        if (eventType == 0x0020) { // EVENT_SYSTEM_DESKTOPSWITCH (Lock / Unlock / UAC)
            RequestHookStateReset();
            return;
        }
        if (eventType != 3 && eventType != 21 && eventType != 23) return;
        IntPtr target = hwnd != IntPtr.Zero ? hwnd : GetForegroundWindow();
        if (_hook != IntPtr.Zero && target != IntPtr.Zero) {
            // Only reset hook key state when crossing an elevated/UIPI boundary,
            // never during ordinary non-elevated window switches.
            ThreadPool.QueueUserWorkItem(_ => {
                int nowElevated = 0;
                try { nowElevated = IsElevated(target) ? 1 : 0; } catch { nowElevated = 0; }
                int prevElevated = Interlocked.Exchange(ref _fgIsElevated, nowElevated);
                if (nowElevated != prevElevated) RequestHookStateReset();
            });
        }
        if (_ignoreAdminPrompts || active == null) return;
        if (active.WaitOne(0)) {
            lock (reviewLock) { _lastCheckedFg = IntPtr.Zero; }
            return;
        }
        ScheduleForegroundCheck(target);
    }

    static void ScheduleForegroundCheck(IntPtr window) {
        if (_ignoreAdminPrompts || active == null || active.WaitOne(0)) return;
        lock (reviewLock) {
            if (window != IntPtr.Zero && window == _lastCheckedFg) return;
            // Single one-shot 350ms settle timer; never repeats and cancels on rapid Alt+Tab.
            if (_fgTimer == null) _fgTimer = new System.Threading.Timer(CheckPendingForeground, null, 350, Timeout.Infinite);
            else _fgTimer.Change(350, Timeout.Infinite);
        }
    }

    static void CheckPendingForeground(object state) {
        if (_ignoreAdminPrompts || active == null || active.WaitOne(0)) return;
        // Read the live foreground window after settling so splash/proxy transitions still match the real app.
        IntPtr window = GetForegroundWindow();
        if (window == IntPtr.Zero) return;
        lock (reviewLock) {
            if (window == _lastCheckedFg) return;
        }
        try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch {}
        int pid;
        string label;
        if (!IsUserAppWindow(window, out pid, out label)) {
            try {
                if (pid != 0) {
                    string proc = Process.GetProcessById(pid).ProcessName;
                    if (proc.Equals("yasb", StringComparison.OrdinalIgnoreCase) || proc.Equals("explorer", StringComparison.OrdinalIgnoreCase))
                        lock (reviewLock) { _lastCheckedFg = window; }
                }
            } catch {}
            return;
        }
        bool elevated = IsElevated(window);
        lock (reviewLock) { _lastCheckedFg = window; }
        if (!elevated) return;
        RequestHelper(window, "*", pid, label);
    }

    static void RequestHelper(IntPtr window, string action, int adminPid = 0, string adminApp = "") {
        lock (reviewLock) {
            if (active == null || active.WaitOne(0) || GetForegroundWindow() != window ||
                    (reviewAge.IsRunning && reviewAge.ElapsedMilliseconds < 800)) return;
            if (adminPid == 0) {
                GetWindowThreadProcessId(window, out adminPid);
                adminApp = WindowLabel(window, adminPid);
            }
            reviewAge.Restart();
            EmitAction(action, window, adminPid, adminApp);
        }
    }

    private static int StartClipboardChannel() {
        foreach (var pair in _hookActions)
            if ((pair.Key >> 16) != 0) _adminKeys[pair.Key] = pair.Value;
        if (_adminKeys.Count == 0) return 0;
        int pid = Process.GetCurrentProcess().Id;
        string name = @"Local\Yasbrutalist.WinV." + pid;
        active = new EventWaitHandle(false, EventResetMode.ManualReset, name+".Active");
        var stop = new EventWaitHandle(false, EventResetMode.ManualReset, name+".Stop");
        // The listener receives numeric chords only. Action names and commands
        // stay in the normal user process.
        foreach (var pair in _adminKeys) {
            var pressed = new EventWaitHandle(false, EventResetMode.AutoReset, name+".Pressed."+pair.Key);
            ThreadPool.RegisterWaitForSingleObject(pressed, (state, timedOut) => {
                if (active.WaitOne(0)) _pending.Add((string)state);
            }, pair.Value, Timeout.Infinite, false);
        }
        var listener = new Thread(() => {
            bool running = false;
            while (true) {
                if (running) Thread.Sleep(300);
                else active.WaitOne();
                bool now = active.WaitOne(0);
                if (now != running) {
                    running = now;
                    Console.WriteLine("{\"clipboardAdmin\":" + (running ? "true" : "false") + "}");
                    Console.Out.Flush();
                }
                GC.KeepAlive(stop);
            }
        });
        listener.IsBackground = true;
        listener.Start();
        return pid;
    }

    public static void Run(string[] entries, string[] blocks, string screenMode) {
        Run(entries, blocks, screenMode, false);
    }

    public static void Run(string[] entries, string[] blocks, string screenMode, bool ignoreAdminPrompts) {
        StartParentWatch();
        _screenMode = string.IsNullOrEmpty(screenMode) ? "cursor" : screenMode;
        _ignoreAdminPrompts = ignoreAdminPrompts;
        _lastCheckedFg = IntPtr.Zero;
        Interlocked.Exchange(ref _fgIsElevated, 0);
        var actions = Configure(entries, blocks);
        // Slow output or window queries must never stall the keyboard callback.
        var writer = new Thread(() => {
            foreach (var action in _pending.GetConsumingEnumerable()) EmitAction(action);
        });
        writer.IsBackground = true;
        writer.Start();
        // Pre-warm hook helpers before installing WH_KEYBOARD_LL so the first keypress
        // never triggers JIT latency under tight LowLevelHooksTimeout (e.g. 200ms).
        string dummyAct;
        bool dummyMask;
        MatchKey(0, false, 0, out dummyAct, out dummyMask);
        ReconcileState(0, false, null, 0);

        int clipboardOwner = StartClipboardChannel();
        int hookError = 0;
        bool needHook = _hookActions.Count > 0 || _blockedCombos.Count > 0;
        if (needHook) {
            // Never seed _modifiers from GetAsyncKeyState at startup: a modifier still
            // reported down during a restart would stay stuck if its key-up was missed.
            ClearHookKeyState();
            IntPtr fgNow = GetForegroundWindow();
            if (fgNow != IntPtr.Zero) {
                ThreadPool.QueueUserWorkItem(_ => {
                    int el = 0;
                    try { el = IsElevated(fgNow) ? 1 : 0; } catch { el = 0; }
                    Interlocked.Exchange(ref _fgIsElevated, el);
                });
            }
            // Install WH_KEYBOARD_LL on a dedicated AboveNormal message-pump thread
            // with zero I/O, zero WinEvents, and zero locks so Windows never silently
            // unhooks it under LowLevelHooksTimeout (even at 200ms).
            var hookReady = new ManualResetEvent(false);
            _hookProc = new LowLevelKeyboardProc(HookCallback);
            _hookThread = new Thread(() => {
                _hookThreadId = GetCurrentThreadId();
                IntPtr hMod = GetModuleHandleW(null);
                _hook = SetWindowsHookExW(13 /* WH_KEYBOARD_LL */, _hookProc, hMod, 0);
                if (_hook == IntPtr.Zero) hookError = Marshal.GetLastWin32Error();
                hookReady.Set();
                if (_hook == IntPtr.Zero) return;
                try {
                    MSG hMsg;
                    while (GetMessage(out hMsg, IntPtr.Zero, 0, 0) > 0) {
                        TranslateMessage(ref hMsg);
                        DispatchMessage(ref hMsg);
                    }
                } finally {
                    if (_hook != IntPtr.Zero) {
                        UnhookWindowsHookEx(_hook);
                        _hook = IntPtr.Zero;
                    }
                    _hookThreadId = 0;
                }
            }) { IsBackground = true, Priority = ThreadPriority.AboveNormal };
            _hookThread.Start();
            hookReady.WaitOne(3000);
            hookReady.Dispose();
        }

        Console.WriteLine("{\"ready\":true,\"clipboardOwner\":" + clipboardOwner + ",\"count\":" + actions.Count + ",\"hooked\":" + _hookActions.Count + ",\"blocked\":" + _blockedCombos.Count + ",\"hookError\":" + hookError + ",\"hookActive\":" + (_hook != IntPtr.Zero ? "true" : "false") + "}");
        Console.Out.Flush();
        if (clipboardOwner != 0) {
            Console.WriteLine("{\"adminKeys\":\"" + string.Join(",", _adminKeys.Keys) + "\"}");
            Console.Out.Flush();
        }
        if (_hook != IntPtr.Zero || (clipboardOwner != 0 && !_ignoreAdminPrompts)) {
            _winEventProc = new WinEventProc(OnForegroundEvent);
            // WINEVENT_OUTOFCONTEXT (0) | WINEVENT_SKIPOWNPROCESS (2): zero polling, UIPI-safe notifications.
            _winEventHook = SetWinEventHook(3, 3, IntPtr.Zero, _winEventProc, 0, 0, 2); // EVENT_SYSTEM_FOREGROUND
            _winSwitchHook = SetWinEventHook(21, 23, IntPtr.Zero, _winEventProc, 0, 0, 2); // SWITCHEND / MINIMIZEEND
            _winDesktopHook = SetWinEventHook(0x0020, 0x0020, IntPtr.Zero, _winEventProc, 0, 0, 2); // EVENT_SYSTEM_DESKTOPSWITCH
            if (!_ignoreAdminPrompts) {
                if (clipboardOwner != 0) ScheduleForegroundCheck(GetForegroundWindow());
            }
        }
        if (actions.Count == 0 && _hook == IntPtr.Zero && _winEventHook == IntPtr.Zero && _winSwitchHook == IntPtr.Zero && _winDesktopHook == IntPtr.Zero) return;

        try {
            MSG msg;
            while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0) {
                if (msg.message == 0x0312) { // WM_HOTKEY
                    int id = (int)msg.wParam;
                    string act;
                    if (actions.TryGetValue(id, out act)) {
                        _pending.Add(act);
                    }
                } else {
                    TranslateMessage(ref msg);
                    DispatchMessage(ref msg);
                }
            }
        } finally {
            if (_winEventHook != IntPtr.Zero) {
                UnhookWinEvent(_winEventHook);
                _winEventHook = IntPtr.Zero;
            }
            if (_winSwitchHook != IntPtr.Zero) {
                UnhookWinEvent(_winSwitchHook);
                _winSwitchHook = IntPtr.Zero;
            }
            if (_winDesktopHook != IntPtr.Zero) {
                UnhookWinEvent(_winDesktopHook);
                _winDesktopHook = IntPtr.Zero;
            }
            if (_fgTimer != null) {
                _fgTimer.Dispose();
                _fgTimer = null;
            }
            if (_hookThreadId != 0) {
                PostThreadMessageW(_hookThreadId, 0x0012 /* WM_QUIT */, UIntPtr.Zero, IntPtr.Zero);
                if (_hookThread != null) _hookThread.Join(500);
            }
            foreach (var id in actions.Keys) {
                UnregisterHotKey(IntPtr.Zero, id);
            }
        }
    }
}
