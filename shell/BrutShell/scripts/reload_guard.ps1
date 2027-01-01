# One session-local waiter. No polling during normal use or permanent startup entry.
param([int]$WatchPid)
$ErrorActionPreference = 'Stop'

function Get-ReloadState([string[]]$Lines, [datetime]$Started, [datetime]$Now) {
    $reload = $null
    $state = 'ignore'
    foreach ($line in $Lines) {
        if ($line -notmatch '^(\d{4}-\d{2}-\d{2} \d\d:\d\d:\d\d,\d{3}) .+?\[root/([^]]+)\]: (.*)$') { continue }
        $time = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd HH:mm:ss,fff', $null)
        $module = $Matches[2]
        $message = $Matches[3]
        if ($time -lt $Started -or $time -gt $Now -or ($Now - $time).TotalSeconds -gt 45) { continue }
        if ($module -like 'controller.py:*' -and $message -eq 'Reloading Application because of screen update.') {
            $reload = $time
            $state = 'reload'
        } elseif ($message -like 'YASB v*' -and $state -eq 'reload') {
            $state = 'startup'
        } elseif ($module -like 'single_instance.py:*' -and $state -eq 'startup' -and $message -like 'Waiting for previous YASB instance*') {
            $state = 'waiting'
        } elseif ($module -like 'single_instance.py:*' -and $state -eq 'waiting' -and
                  $message -eq 'Timeout waiting for previous instance. Aborting start.' -and ($time - $reload).TotalSeconds -le 30) {
            $state = 'retry'
        } elseif ($module -like 'single_instance.py:*' -or $message -match '^(YASB v|Reloading Application|Stopping YASB|Exiting YASB|Shutting down YASB)') {
            $state = 'ignore'
        }
    }
    return $state
}

if ($MyInvocation.InvocationName -eq '.') { return }
if (!$WatchPid) {
    $owner = (Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId
    if (!$owner -or (Get-Process -Id $owner).ProcessName -ne 'yasb') { exit }
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -WorkingDirectory $env:TEMP -ArgumentList @(
        '-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-File',('"' + $PSCommandPath + '"'),'-WatchPid',$owner)
    exit
}

$bar = Get-Process -Id $WatchPid
if ($bar.ProcessName -ne 'yasb' -or $bar.SessionId -ne [Diagnostics.Process]::GetCurrentProcess().SessionId) { exit }
$started = $bar.StartTime
$session = $bar.SessionId
$claimed = $false
$guard = [Threading.Mutex]::new($true, "Local\YasbrutalistReload-$WatchPid", [ref]$claimed)
if (!$claimed) { exit }
try {
    $bar.WaitForExit()
    $dir = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
    $log = Join-Path $dir 'yasb.log'
    # The timed-out replacement and outgoing process may exit in either order.
    for ($attempt = 0; $attempt -lt 8; $attempt++) {
        Start-Sleep -Milliseconds 750
        $state = Get-ReloadState (Get-Content -LiteralPath $log -Tail 400) $started (Get-Date)
        if ($state -eq 'ignore') { break }
        if ($state -ne 'retry') { continue }
        if (Get-Process -Name yasb -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session) { continue }
        if ((& yasbc -c | Out-String).Trim() -ne $dir) { break }
        $header = Get-Content -LiteralPath (Join-Path $dir 'config.yaml') -Encoding UTF8 -TotalCount 1
        if (!$header.StartsWith('# Yasbrutalist v1 ')) { break }
        if (($header.Substring('# Yasbrutalist v1 '.Length) | ConvertFrom-Json).screenRecovery -eq $false) { break }
        if (!(Get-Process -Name yasb -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session)) {
            & yasbc start --silent | Out-Null
        }
        break
    }
} finally {
    $guard.ReleaseMutex()
    $guard.Dispose()
}
