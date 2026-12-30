# Probe the Everything IPC version without running a search.
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class EverythingStatus {
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    public static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeout(IntPtr handle, uint msg, UIntPtr w, IntPtr l, uint flags, uint timeout, out UIntPtr result);
}
"@
$state = 'offline'
foreach ($name in 'EVERYTHING_TASKBAR_NOTIFICATION','EVERYTHING_TASKBAR_NOTIFICATION_(1.5a)') {
    $hwnd = [EverythingStatus]::FindWindow($name, $null)
    if ($hwnd -eq [IntPtr]::Zero) { continue }
    $state = 'unresponsive'
    $major = [UIntPtr]::Zero
    $ok = [EverythingStatus]::SendMessageTimeout($hwnd, 0x400, [UIntPtr]::Zero, [IntPtr]::Zero, 2, 800, [ref]$major)
    if ($ok -ne [IntPtr]::Zero -and $major.ToUInt64() -gt 0) {
        $state = 'connected'
        break
    }
}
@{state=$state} | ConvertTo-Json -Compress
