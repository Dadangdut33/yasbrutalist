# The wheel and the Windows bundle ship the same probes as the development scripts.
param([ValidateSet('health','start','stop','kill','restart','reload')][string]$Action)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$tools = Join-Path $PSScriptRoot 'tools'
if (!(Test-Path -LiteralPath $tools)) { $tools = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts' }
. (Join-Path $tools 'bar-health.ps1')
$bars = @(Get-YasbSessionProcess)
if ($Action -eq 'health') {
    $result = @(
        foreach ($bar in $bars) {
            $probe = [Yasbrutalist.BarProbe]::new($bar.Id)
            @{ pid = $bar.Id; visible = $probe.Visible; total = $probe.Total; responding = $probe.Responding }
        }
    )
    ConvertTo-Json -InputObject $result -Compress
    exit 0
}
if ($Action -eq 'kill') {
    foreach ($bar in $bars) {
        if (!$bar.HasExited) { $bar.Kill() }
        if (!$bar.WaitForExit(5000)) { throw "YASB PID $($bar.Id) did not exit." }
    }
    Write-Output "Stopped $($bars.Count) YASB process(es) in your Windows session."
    exit 0
}
if ($Action -eq 'start' -and $bars.Count) { Write-Output 'YASB is already running.'; exit 0 }
if ($Action -in 'start','restart') {
    & (Join-Path $tools 'restart-bar.ps1') -Confirm:$false
    exit 0
}
if (!$bars.Count) {
    if ($Action -eq 'stop') { Write-Output 'YASB is already stopped.'; exit 0 }
    throw 'YASB is stopped. Use Start first.'
}
$cli = Get-Command yasbc.exe
& $cli.Source $Action
if ($LASTEXITCODE -ne 0) { throw "yasbc $Action failed ($LASTEXITCODE)." }
if ($Action -eq 'stop') {
    foreach ($bar in $bars) {
        if (!$bar.WaitForExit(12000)) { throw 'YASB did not stop. Use Kill to force it to exit.' }
    }
    Write-Output 'YASB stopped.'
} else { Write-Output 'Requested a YASB reload.' }
