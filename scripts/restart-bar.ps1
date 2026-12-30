# Avoid overlapping processes during yasbc reload, especially after a Qt shutdown crash.
[CmdletBinding(SupportsShouldProcess)]
param([switch]$Hard, [ValidateRange(10, 180)][int]$TimeoutSeconds = 45)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$cli = Get-Command yasbc.exe
. "$PSScriptRoot\bar-health.ps1"
$running = Get-YasbSessionProcess
$operation = if ($running) { 'Stop, wait for exit and start' } else { 'Start' }
if (!$PSCmdlet.ShouldProcess('YASB', $operation)) { return }
if ($running) {
    $grace = if ($Hard) { 2 } else { 15 }
    & "$PSScriptRoot\kill-bar.ps1" -GraceSeconds $grace -Confirm:$false
}
Write-Output 'Starting YASB and waiting for responsive bar windows...'
& $cli.Source start --silent
if ($LASTEXITCODE -ne 0) { throw "yasbc start failed (exit $LASTEXITCODE)." }

$timer = [Diagnostics.Stopwatch]::StartNew()
$last = ''
$stableSince = 0
$responses = 0
while ($timer.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
    Start-Sleep -Milliseconds 750
    $bar = Get-YasbSessionProcess | Select-Object -First 1
    if (!$bar) {
        if ($last -or $timer.Elapsed.TotalSeconds -gt 10) { throw 'YASB exited during startup. Check yasb.log.' }
        continue
    }
    $probe = [Yasbrutalist.BarProbe]::new($bar.Id)
    $state = "PID $($bar.Id), $($probe.Visible) of $($probe.Total) bar windows visible"
    if ($state -ne $last) {
        Write-Output $state
        $last = $state
        $stableSince = $timer.Elapsed.TotalSeconds
        $responses = 0
    }
    # YASB processes messages between individual monitors during startup.
    if (!$probe.Responding) { $responses = 0; continue }
    $responses++
    if ($responses -ge 2 -and ($timer.Elapsed.TotalSeconds - $stableSince) -ge 4) {
        Write-Output "YASB responding with a stable window count after $([int]$timer.Elapsed.TotalSeconds)s."
        return
    }
}
throw "YASB startup unconfirmed after ${TimeoutSeconds}s ($last). Check yasb.log and run .\scripts\dev.ps1 status."
