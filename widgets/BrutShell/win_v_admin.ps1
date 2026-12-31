# Optional session helper for configured shortcuts in administrator apps.
# Only numeric shortcut codes cross the elevation boundary. Each code can
# signal one existing action in the normal user process.
param([Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$OwnerId,
      [ValidatePattern('^[0-9]{1,7}(,[0-9]{1,7})*$')][string]$Keys,
      [ValidateSet('Start','Stop','Listen')][string]$Mode = 'Start')
$ErrorActionPreference = 'Stop'
$channel = "Local\Yasbrutalist.WinV.$OwnerId"
if ($Mode -eq 'Stop') {
    $stop = [Threading.EventWaitHandle]::OpenExisting("$channel.Stop")
    try { $stop.Set() | Out-Null } finally { $stop.Dispose() }
    exit 0
}
if (!$Keys) { throw 'Missing shortcut codes.' }
# Reject malformed chords before opening the session or asking for elevation.
# The listener independently validates its input at the privilege boundary.
foreach ($item in $Keys.Split(',')) {
    $code = [int]$item
    $modifiers = $code -shr 16
    $vk = $code -band 65535
    if ($modifiers -lt 1 -or $modifiers -gt 15 -or $vk -lt 8 -or $vk -gt 254) {
        throw 'Invalid shortcut code'
    }
}
if ($Mode -eq 'Start') {
    $active = [Threading.EventWaitHandle]::OpenExisting("$channel.Active")
    try {
        if ($active.WaitOne(0)) { exit 0 }
        $exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        # Keep the Win32 error code even on localized Windows installations.
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = $exe
        $start.Arguments = '-NoProfile -NonInteractive -File "' + $PSCommandPath + '" -OwnerId ' + $OwnerId + ' -Mode Listen -Keys ' + $Keys
        $start.UseShellExecute = $true
        $start.Verb = 'runas'
        $start.WindowStyle = 'Hidden'
        try {
            $helper = [Diagnostics.Process]::Start($start)
        } catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause -is [ComponentModel.Win32Exception] -and $cause.NativeErrorCode -eq 1223) {
                Write-Output 'cancelled'
                exit 1223
            }
            throw
        }
        Write-Output 'approved'
        for ($i=0; $i -lt 100; $i++) {
            if ($active.WaitOne(100)) { exit 0 }
            if ($helper.HasExited) { break }
        }
        throw 'Shortcut helper could not start.'
    } finally { $active.Dispose() }
}

Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Threading;

public static class ElevatedClipboardShortcut {
    delegate IntPtr Hook(int code, IntPtr msg, IntPtr data);
    static readonly Hook callback = Intercept;
    static readonly Dictionary<int, EventWaitHandle> bindings = new Dictionary<int, EventWaitHandle>();
    static readonly HashSet<int> triggerKeys = new HashSet<int>();
    static readonly HashSet<int> held = new HashSet<int>();
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out int pid);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint rights, bool inherit, int pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("advapi32.dll")] static extern bool OpenProcessToken(IntPtr p, uint rights, out IntPtr token);
    [DllImport("advapi32.dll")] static extern bool GetTokenInformation(IntPtr t, int kind, out int value, int size, out int read);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] static extern IntPtr SetWindowsHookExW(int type, Hook proc, IntPtr module, uint thread);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr hook);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr msg, IntPtr data);
    [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandleW(string name);
    [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] static extern int GetMessageW(out Msg m, IntPtr hwnd, uint from, uint to);
    [DllImport("user32.dll")] static extern UIntPtr SetTimer(IntPtr hwnd, UIntPtr id, uint ms, IntPtr proc);
    [DllImport("user32.dll")] static extern bool KillTimer(IntPtr hwnd, UIntPtr id);
    [StructLayout(LayoutKind.Sequential)]
    struct Msg { public IntPtr hwnd; public uint id; public UIntPtr wp; public IntPtr lp; public uint time; public int x,y; public uint reserved; }

    static bool ForegroundElevated() {
        int pid, elevated, read;
        GetWindowThreadProcessId(GetForegroundWindow(), out pid);
        IntPtr process = OpenProcess(0x1000, false, pid); // QUERY_LIMITED_INFORMATION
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

    static bool Down(int key) { return (GetAsyncKeyState(key) & 0x8000) != 0; }
    static IntPtr Intercept(int code, IntPtr msg, IntPtr data) {
        if (code == 0 && triggerKeys.Contains(Marshal.ReadInt32(data))) {
            int vk = Marshal.ReadInt32(data);
            bool up = (Marshal.ReadInt32(data,8) & 0x80) != 0;
            if (held.Contains(vk)) {
                if (up) held.Remove(vk);
                return (IntPtr)1;
            }
            int mods = (Down(0x12) ? 1 : 0) | (Down(0x11) ? 2 : 0) | (Down(0x10) ? 4 : 0)
                     | (Down(0x5B) || Down(0x5C) ? 8 : 0);
            EventWaitHandle pressed;
            if (!up && !Down(vk) && bindings.TryGetValue((mods << 16) | vk, out pressed) && ForegroundElevated()) {
                held.Add(vk);
                if ((mods & 8) != 0) {
                    keybd_event(0xFF, 0, 0, UIntPtr.Zero);
                    keybd_event(0xFF, 0, 2, UIntPtr.Zero);
                }
                pressed.Set();
                return (IntPtr)1;
            }
        }
        return CallNextHookEx(IntPtr.Zero, code, msg, data);
    }

    public static void Listen(int ownerId, string name, string keys) {
        using (var owner = Process.GetProcessById(ownerId))
        using (var active = EventWaitHandle.OpenExisting(name+".Active"))
        using (var stop = EventWaitHandle.OpenExisting(name+".Stop")) {
            if (owner.HasExited || active.WaitOne(0)) return;
            foreach (string item in keys.Split(',')) {
                int key = int.Parse(item), vk = key & 65535;
                if ((key >> 16) < 1 || (key >> 16) > 15 || vk < 8 || vk > 254)
                    throw new ArgumentException("Invalid shortcut code");
                bindings.Add(key, EventWaitHandle.OpenExisting(name+".Pressed."+key));
                triggerKeys.Add(vk);
            }
            stop.Reset();
            UIntPtr timer = SetTimer(IntPtr.Zero, UIntPtr.Zero, 400, IntPtr.Zero);
            if (timer == UIntPtr.Zero) return;
            IntPtr hook = SetWindowsHookExW(13, callback, GetModuleHandleW(null), 0);
            try {
                if (hook == IntPtr.Zero) throw new InvalidOperationException("Could not register shortcuts");
                active.Set();
                Msg msg;
                while (GetMessageW(out msg,IntPtr.Zero,0,0)>0) {
                    if (owner.HasExited || stop.WaitOne(0)) break;
                }
            } finally {
                if (hook!=IntPtr.Zero) UnhookWindowsHookEx(hook);
                active.Reset();
                foreach (var signal in bindings.Values) signal.Dispose();
                KillTimer(IntPtr.Zero,timer);
            }
        }
    }
}
'@
[ElevatedClipboardShortcut]::Listen($OwnerId, $channel, $Keys)
