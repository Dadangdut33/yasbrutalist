param(
    [string]$ProcessName = "",
    [long]$Hwnd = 0
)

$ErrorActionPreference = 'SilentlyContinue'

if (-not $ProcessName -and $Hwnd -gt 0) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class BrutHwndPid {
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
}
"@ -ErrorAction SilentlyContinue
    [uint32]$winPid = 0
    [BrutHwndPid]::GetWindowThreadProcessId([IntPtr]$Hwnd, [ref]$winPid) | Out-Null
    if ($winPid -gt 0) {
        $owner = Get-Process -Id $winPid -ErrorAction SilentlyContinue
        if ($owner) { $ProcessName = $owner.ProcessName }
    }
}

$base = ($ProcessName -replace '\.exe$', '').Trim()
if (-not $base) {
    [pscustomobject]@{ ok = $false; name = ""; count = 0; cpu = 0.0; ramMb = 0; gpu = 0.0 } | ConvertTo-Json -Compress
    exit 0
}

$procs = @(Get-Process -Name $base -ErrorAction SilentlyContinue)
$count = $procs.Count
if ($count -eq 0) {
    [pscustomobject]@{ ok = $true; name = $base; count = 0; cpu = 0.0; ramMb = 0; gpu = 0.0 } | ConvertTo-Json -Compress
    exit 0
}

$pids = @($procs | ForEach-Object { [int]$_.Id })
$ramBytes = ($procs | Measure-Object -Property WorkingSet64 -Sum).Sum
$ramMb = [int][Math]::Round(($ramBytes) / 1MB)

$cpu = 0.0
try {
    $cores = [Math]::Max(1, [Environment]::ProcessorCount)
    $pidFilter = ($pids | Select-Object -First 24 | ForEach-Object { "IDProcess = $_" }) -join " OR "
    $perf = @(Get-CimInstance -ClassName Win32_PerfFormattedData_PerfProc_Process -Filter $pidFilter -Property PercentProcessorTime -ErrorAction SilentlyContinue)
    if ($perf.Count -gt 0) {
        $rawCpu = ($perf | Measure-Object -Property PercentProcessorTime -Sum).Sum
        $cpu = [Math]::Round([Math]::Min(100.0, [double]$rawCpu / $cores), 1)
    }
} catch {}

$gpu = 0.0
try {
    $gpuFilter = ($pids | Select-Object -First 16 | ForEach-Object { "Name LIKE 'pid_${_}_%'" }) -join " OR "
    $gRows = @(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -Filter $gpuFilter -Property UtilizationPercentage -ErrorAction SilentlyContinue)
    if ($gRows.Count -gt 0) {
        $gSum = ($gRows | Measure-Object -Property UtilizationPercentage -Sum).Sum
        $gpu = [Math]::Round([Math]::Min(100.0, [double]$gSum), 1)
    }
} catch {}

[pscustomobject]@{
    ok = $true
    name = $base
    count = $count
    cpu = $cpu
    ramMb = $ramMb
    gpu = $gpu
} | ConvertTo-Json -Compress
