param([int]$EndId = 0, [string]$StartedTicks = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)

if ($EndId) {
    try {
        $target = [Diagnostics.Process]::GetProcessById($EndId)
        # Hold a handle while checking identity. Never act on a recycled PID.
        $null = $target.Handle
        if (!$StartedTicks -or $target.StartTime.ToUniversalTime().Ticks.ToString() -ne $StartedTicks) {
            throw 'The process changed. Refresh the list.'
        }
        if ($target.SessionId -ne [Diagnostics.Process]::GetCurrentProcess().SessionId -or
            $target.ProcessName -in 'yasb','csrss','winlogon','dwm','wininit','smss','lsass','services','System') {
            throw 'This system or shell process is protected.'
        }
        $target.Kill()
        $result = @{ok=$true}
    } catch { $result = @{ok=$false; error=$_.Exception.Message} }
    [Console]::Out.WriteLine(($result | ConvertTo-Json -Compress))
    exit 0
}

$sample = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
$items = foreach ($proc in [Diagnostics.Process]::GetProcesses()) {
    try {
        if ($proc.Id -eq 0 -or $proc.Id -eq $PID) { continue }
        $start = $null
        $cpuMs = $null
        try { $start = $proc.StartTime } catch {}
        try { $cpuMs = $proc.TotalProcessorTime.TotalMilliseconds } catch {}
        [ordered]@{
            pid = $proc.Id
            name = $proc.ProcessName
            ram = [Math]::Round($proc.WorkingSet64 / 1MB, 1)
            cpuMs = $cpuMs
            threads = $proc.Threads.Count
            started = if ($start) { $start.ToString('HH:mm:ss') } else { '' }
            ticks = if ($start) { $start.ToUniversalTime().Ticks.ToString() } else { '' }
        }
    } catch { continue } finally { $proc.Dispose() }
}
[Console]::Out.WriteLine((@{
    ok = $true
    sampledAt = $sample
    cores = [Environment]::ProcessorCount
    items = @($items)
} | ConvertTo-Json -Depth 4 -Compress))
