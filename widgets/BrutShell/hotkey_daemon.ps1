param(
    [Parameter(Mandatory = $true)][string]$Spec,
    [ValidateSet('cursor', 'active', 'primary')][string]$ScreenMode = 'cursor'
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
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

    public static void Run(string[] entries, string screenMode) {
        var actions = new Dictionary<int, string>();
        int nextId = 1;
        foreach (var entry in entries) {
            int sep = entry.IndexOf('=');
            if (sep <= 0) continue;
            string action = entry.Substring(0, sep).Trim();
            string combo = entry.Substring(sep + 1).Trim();
            uint mods, vk;
            if (!ParseCombo(combo, out mods, out vk)) continue;
            if (RegisterHotKey(IntPtr.Zero, nextId, mods, vk)) {
                actions[nextId] = action;
                nextId++;
            }
        }
        Console.WriteLine("{\"ready\":true,\"count\":" + actions.Count + "}");
        Console.Out.Flush();
        if (actions.Count == 0) return;

        try {
            MSG msg;
            while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0) {
                if (msg.message == 0x0312) { // WM_HOTKEY
                    int id = (int)msg.wParam;
                    string act;
                    if (actions.TryGetValue(id, out act)) {
                        int px = 0, py = 0;
                        bool hasPt = false;
                        if (screenMode == "active") {
                            IntPtr fg = GetForegroundWindow();
                            RECT r;
                            if (fg != IntPtr.Zero && GetWindowRect(fg, out r)) {
                                px = (r.Left + r.Right) / 2;
                                py = (r.Top + r.Bottom) / 2;
                                hasPt = true;
                            }
                        }
                        if (!hasPt && screenMode != "primary") {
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
                }
            }
        } finally {
            foreach (var id in actions.Keys) {
                UnregisterHotKey(IntPtr.Zero, id);
            }
        }
    }
}
"@

$entries = @($Spec -split ';' | Where-Object { $_ -and $_.Contains('=') })
[YbHotkeyDaemon]::Run($entries, $ScreenMode)
