# Optional, session-only Win+V support for foreground apps running as administrator.
# Never reads shell configuration, clipboard data, or commands. The only outgoing
# action is a signal to the normal user's existing Clipboard+ shortcut handler.
param([Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$OwnerId,
      [ValidateSet('Start','Stop','Listen')][string]$Mode = 'Start')
$ErrorActionPreference = 'Stop'
$channel = "Local\Yasbrutalist.WinV.$OwnerId"
if ($Mode -eq 'Stop') {
    $stop = [Threading.EventWaitHandle]::OpenExisting("$channel.Stop")
    try { $stop.Set() | Out-Null } finally { $stop.Dispose() }
    exit 0
}
if ($Mode -eq 'Start') {
    $active = [Threading.EventWaitHandle]::OpenExisting("$channel.Active")
    try {
        if ($active.WaitOne(0)) { exit 0 }
        $exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        # Keep the Win32 error code even on localized Windows installations.
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = $exe
        $start.Arguments = '-NoProfile -NonInteractive -File "' + $PSCommandPath + '" -OwnerId ' + $OwnerId + ' -Mode Listen'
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
        throw 'Win+V helper could not start.'
    } finally { $active.Dispose() }
}

Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

public static class ElevatedClipboardShortcut {
    delegate IntPtr Hook(int code, IntPtr msg, IntPtr data);
    static readonly Hook callback = Intercept;
    static EventWaitHandle pressed;
    static bool held;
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
        if (code == 0 && Marshal.ReadInt32(data) == 0x56) { // Only V
            bool up = (Marshal.ReadInt32(data,8) & 0x80) != 0;
            if (held) {
                if (up) held = false;
                return (IntPtr)1;
            }
            if (!up && !Down(0x56) && (Down(0x5B) || Down(0x5C)) &&
                !Down(0x10) && !Down(0x11) && !Down(0x12) && ForegroundElevated()) {
                held = true;
                // Mask the Start menu on Win release after consuming V.
                keybd_event(0xFF, 0, 0, UIntPtr.Zero);
                keybd_event(0xFF, 0, 2, UIntPtr.Zero);
                pressed.Set();
                return (IntPtr)1;
            }
        }
        return CallNextHookEx(IntPtr.Zero, code, msg, data);
    }

    public static void Listen(int ownerId, string name) {
        using (var owner = Process.GetProcessById(ownerId))
        using (var active = EventWaitHandle.OpenExisting(name+".Active"))
        using (var stop = EventWaitHandle.OpenExisting(name+".Stop"))
        using (pressed = EventWaitHandle.OpenExisting(name+".Pressed")) {
            if (owner.HasExited || active.WaitOne(0)) return;
            stop.Reset();
            UIntPtr timer = SetTimer(IntPtr.Zero, UIntPtr.Zero, 400, IntPtr.Zero);
            if (timer == UIntPtr.Zero) return;
            IntPtr hook = SetWindowsHookExW(13, callback, GetModuleHandleW(null), 0);
            try {
                if (hook == IntPtr.Zero) throw new InvalidOperationException("Could not register Win+V");
                active.Set();
                Msg msg;
                while (GetMessageW(out msg,IntPtr.Zero,0,0)>0) {
                    if (owner.HasExited || stop.WaitOne(0)) break;
                }
            } finally {
                if (hook!=IntPtr.Zero) UnhookWindowsHookEx(hook);
                active.Reset();
                KillTimer(IntPtr.Zero,timer);
            }
        }
    }
}
'@
[ElevatedClipboardShortcut]::Listen($OwnerId, $channel)
