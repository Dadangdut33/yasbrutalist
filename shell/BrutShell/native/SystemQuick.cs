using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.Win32;

// Native Windows quick-system helpers for Display projection (Win+P),
// Windows Accessibility toggles (Win+A), and OS Airplane mode status reading.
public static class YbSystemQuick {
    [StructLayout(LayoutKind.Sequential)]
    private struct STICKYKEYS {
        public uint cbSize;
        public uint dwFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct KEYBDINPUT {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Explicit, Size = 40)]
    private struct INPUT {
        [FieldOffset(0)] public uint type;
        [FieldOffset(8)] public KEYBDINPUT ki;
    }

    [DllImport("user32.dll")]
    private static extern int GetDisplayConfigBufferSizes(uint flags, out uint numPathArrayElements, out uint numModeInfoArrayElements);

    [DllImport("user32.dll")]
    private static extern int QueryDisplayConfig(uint flags, ref uint numPathArrayElements, byte[] pathArray,
        ref uint numModeInfoArrayElements, byte[] modeInfoArray, out uint currentTopologyId);

    [DllImport("user32.dll")]
    private static extern bool SystemParametersInfoW(uint uiAction, uint uiParam, ref STICKYKEYS pvParam, uint fWinIni);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SendMessageTimeoutW(IntPtr hwnd, uint msg, UIntPtr wParam, string lParam, uint flags, uint timeout, out UIntPtr result);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    private const uint QDC_DATABASE_CURRENT = 0x00000004;
    private const uint SPI_GETSTICKYKEYS = 0x003A;
    private const uint SPI_SETSTICKYKEYS = 0x003B;
    private const uint SKF_STICKYKEYSON = 0x00000001;
    private const uint SPIF_UPDATEINIFILE = 0x0001;
    private const uint SPIF_SENDCHANGE = 0x0002;
    private const uint WM_SETTINGCHANGE = 0x001A;
    private const uint KEYEVENTF_KEYUP = 0x0002;

    public static string GetDisplayTopology() {
        try {
            uint nPaths, nModes;
            if (GetDisplayConfigBufferSizes(QDC_DATABASE_CURRENT, out nPaths, out nModes) != 0) return "extend";
            byte[] paths = new byte[Math.Max(1u, nPaths) * 72];
            byte[] modes = new byte[Math.Max(1u, nModes) * 64];
            uint topo;
            if (QueryDisplayConfig(QDC_DATABASE_CURRENT, ref nPaths, paths, ref nModes, modes, out topo) != 0) return "extend";
            switch (topo) {
                case 0x01: return "internal";
                case 0x02: return "clone";
                case 0x04: return "extend";
                case 0x08: return "external";
                default: return "extend";
            }
        } catch {
            return "extend";
        }
    }

    public static bool SetDisplayTopology(string mode) {
        string arg;
        switch ((mode ?? "").Trim().ToLowerInvariant()) {
            case "internal": arg = "/internal"; break;
            case "clone": arg = "/clone"; break;
            case "extend": arg = "/extend"; break;
            case "external": arg = "/external"; break;
            default: return false;
        }
        try {
            string exe = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), "DisplaySwitch.exe");
            var psi = new ProcessStartInfo {
                FileName = exe,
                Arguments = arg,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (var p = Process.Start(psi)) {
                return p != null;
            }
        } catch {
            return false;
        }
    }

    private static bool IsProcessRunning(string name) {
        try {
            var procs = Process.GetProcessesByName(name);
            bool found = procs.Length > 0;
            foreach (var p in procs) { try { p.Dispose(); } catch {} }
            return found;
        } catch {
            return false;
        }
    }

    private static bool ToggleProcess(string processName, string exeName, bool enable) {
        try {
            if (enable) {
                if (IsProcessRunning(processName)) return true;
                string full = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), exeName);
                var psi = new ProcessStartInfo {
                    FileName = System.IO.File.Exists(full) ? full : exeName,
                    UseShellExecute = true
                };
                using (var p = Process.Start(psi)) { return p != null; }
            } else {
                var procs = Process.GetProcessesByName(processName);
                foreach (var p in procs) {
                    try {
                        if (!p.CloseMainWindow()) p.Kill();
                        else if (!p.WaitForExit(1200)) p.Kill();
                    } catch {
                        try { p.Kill(); } catch {}
                    } finally {
                        try { p.Dispose(); } catch {}
                    }
                }
                return true;
            }
        } catch {
            return false;
        }
    }

    public static bool GetStickyKeys() {
        var sk = new STICKYKEYS { cbSize = (uint)Marshal.SizeOf(typeof(STICKYKEYS)) };
        if (!SystemParametersInfoW(SPI_GETSTICKYKEYS, sk.cbSize, ref sk, 0)) return false;
        return (sk.dwFlags & SKF_STICKYKEYSON) != 0;
    }

    public static bool SetStickyKeys(bool enable) {
        var sk = new STICKYKEYS { cbSize = (uint)Marshal.SizeOf(typeof(STICKYKEYS)) };
        if (!SystemParametersInfoW(SPI_GETSTICKYKEYS, sk.cbSize, ref sk, 0)) return false;
        if (enable) sk.dwFlags |= SKF_STICKYKEYSON;
        else sk.dwFlags &= ~SKF_STICKYKEYSON;
        return SystemParametersInfoW(SPI_SETSTICKYKEYS, sk.cbSize, ref sk, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE);
    }

    private static int ReadHkcuDword(string subKey, string valueName, int fallback) {
        try {
            using (var k = Registry.CurrentUser.OpenSubKey(subKey, false)) {
                if (k == null) return fallback;
                object v = k.GetValue(valueName);
                return v != null ? Convert.ToInt32(v) : fallback;
            }
        } catch {
            return fallback;
        }
    }

    private static bool WriteHkcuDword(string subKey, string valueName, int value) {
        try {
            using (var k = Registry.CurrentUser.CreateSubKey(subKey)) {
                if (k == null) return false;
                k.SetValue(valueName, value, RegistryValueKind.DWord);
                return true;
            }
        } catch {
            return false;
        }
    }

    private static void BroadcastSettingChange(string area) {
        UIntPtr res;
        SendMessageTimeoutW(new IntPtr(0xFFFF), WM_SETTINGCHANGE, UIntPtr.Zero, area, 0x0002, 500, out res);
    }

    private static void SendWinCtrlC() {
        var inputs = new INPUT[6];
        ushort[] keys = new ushort[] { 0x5B /* LWIN */, 0x11 /* CTRL */, 0x43 /* C */ };
        for (int i = 0; i < 3; ++i) {
            inputs[i].type = 1;
            inputs[i].ki.wVk = keys[i];
        }
        for (int i = 0; i < 3; ++i) {
            inputs[3 + i].type = 1;
            inputs[3 + i].ki.wVk = keys[2 - i];
            inputs[3 + i].ki.dwFlags = KEYEVENTF_KEYUP;
        }
        SendInput((uint)inputs.Length, inputs, Marshal.SizeOf(typeof(INPUT)));
    }

    public static bool GetColorFilters() {
        return ReadHkcuDword(@"Software\Microsoft\ColorFiltering", "Active", 0) != 0;
    }

    public static bool SetColorFilters(bool enable) {
        bool cur = GetColorFilters();
        if (cur == enable) return true;
        int hotkeyOn = ReadHkcuDword(@"Software\Microsoft\ColorFiltering", "HotkeyEnabled", 0);
        if (hotkeyOn != 0) {
            SendWinCtrlC();
            return true;
        }
        if (ReadHkcuDword(@"Software\Microsoft\ColorFiltering", "FilterType", -1) < 0) {
            WriteHkcuDword(@"Software\Microsoft\ColorFiltering", "FilterType", 0);
        }
        bool ok = WriteHkcuDword(@"Software\Microsoft\ColorFiltering", "Active", enable ? 1 : 0);
        BroadcastSettingChange("ColorFiltering");
        return ok;
    }

    public static bool GetMonoAudio() {
        return ReadHkcuDword(@"Software\Microsoft\Multimedia\Audio", "AccessibilityMonoMixState", 0) != 0;
    }

    public static bool SetMonoAudio(bool enable) {
        bool ok = WriteHkcuDword(@"Software\Microsoft\Multimedia\Audio", "AccessibilityMonoMixState", enable ? 1 : 0);
        BroadcastSettingChange("Multimedia");
        return ok;
    }

    public static bool GetAirplaneOsState() {
        try {
            using (var k = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\RadioManagement\SystemRadioState", false)) {
                if (k == null) return false;
                object v = k.GetValue("");
                return v != null && Convert.ToInt32(v) != 0;
            }
        } catch {
            return false;
        }
    }

    public static bool GetMagnifier() { return IsProcessRunning("Magnify"); }
    public static bool GetNarrator() { return IsProcessRunning("Narrator"); }
    public static bool GetLiveCaptions() { return IsProcessRunning("LiveCaptions"); }
    public static bool GetVoiceAccess() { return IsProcessRunning("VoiceAccess"); }

    public static bool SetAccessibility(string feature, bool enable) {
        switch ((feature ?? "").Trim()) {
            case "magnifier": return ToggleProcess("Magnify", "Magnify.exe", enable);
            case "narrator": return ToggleProcess("Narrator", "Narrator.exe", enable);
            case "colorFilters": return SetColorFilters(enable);
            case "liveCaptions": return ToggleProcess("LiveCaptions", "LiveCaptions.exe", enable);
            case "monoAudio": return SetMonoAudio(enable);
            case "voiceAccess": return ToggleProcess("VoiceAccess", "VoiceAccess.exe", enable);
            case "stickyKeys": return SetStickyKeys(enable);
            default: return false;
        }
    }
}
