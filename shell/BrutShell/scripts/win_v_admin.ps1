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

Add-Type -Path (Join-Path $PSScriptRoot '..\native\WinVAdmin.cs')
[ElevatedClipboardShortcut]::Listen($OwnerId, $channel, $Keys)
