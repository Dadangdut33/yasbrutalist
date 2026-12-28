param(
    [ValidateSet('latest', 'cpu', 'ram')][string]$Sort = 'latest',
    [int]$Limit = 15
)
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$list = Get-Process | Where-Object { $_.Id -ne $PID } | ForEach-Object {
    $st = $null
    try { $st = $_.StartTime } catch {}
    $cpu = 0.0
    try { if ($null -ne $_.CPU) { $cpu = [math]::Round([double]$_.CPU, 1) } } catch {}
    $ram = [math]::Round($_.WorkingSet64 / 1MB, 1)
    [pscustomobject]@{
        pid     = $_.Id
        name    = $_.ProcessName
        ram     = $ram
        cpu     = $cpu
        started = if ($st) { $st.ToString('HH:mm:ss') } else { '' }
        ticks   = if ($st) { $st.Ticks } else { 0 }
    }
}

$sorted = switch ($Sort) {
    'cpu' { $list | Sort-Object -Property cpu, ram -Descending }
    'ram' { $list | Sort-Object -Property ram, cpu -Descending }
    default { $list | Where-Object { $_.ticks -gt 0 } | Sort-Object -Property ticks -Descending }
}

$top = @($sorted | Select-Object -First $Limit | ForEach-Object {
    [pscustomobject]@{
        pid     = $_.pid
        name    = $_.name
        ram     = $_.ram
        cpu     = $_.cpu
        started = $_.started
    }
})

ConvertTo-Json -InputObject @{ ok = $true; items = @($top) } -Depth 4 -Compress
