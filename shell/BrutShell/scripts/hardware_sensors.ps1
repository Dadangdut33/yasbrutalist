# Read existing hardware providers only. No driver installation or elevation.
param(
    [switch]$Once,
    [switch]$Report,
    [ValidateSet('auto','LibreHardwareMonitor','OpenHardwareMonitor','off')]
    [string]$Provider = 'auto'
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)

function Get-SensorReadings($Sensors) {
    $values = @{}
    foreach ($row in $Sensors) {
        if ($null -eq $row.Value -or $row.Value -lt 0) { continue }
        $device = switch -Regex ($row.Identifier) {
            '^/(intelcpu|amdcpu|cpu)/' {
                if ($row.Name -match '^CPU Package|^CPU Core \(Tctl/Tdie\)|^CPU Package Power|^CPU PPT$') { 'cpu' }
            }
            '^/(ram|memory|dimm)/' { 'memory' }
            '^/(hdd|ssd|nvme|storage)/' { 'disk' }
            '^/(intelcpu|amdcpu)/.*/power/' { if ($row.Name -match 'DRAM|Memory') { 'memory' } }
        }
        if (!$device) { continue }
        $key = $device + $(if ($row.SensorType -eq 'Power') { 'Power' } else { 'Temp' })
        # Prefer the hottest/highest individual reading, never sum overlapping rails.
        if (!$values.ContainsKey($key) -or $row.Value -gt $values[$key]) {
            $values[$key] = [double]$row.Value
        }
    }
    return $values
}

$providers = switch ($Provider) {
    'auto' { 'LibreHardwareMonitor'; 'OpenHardwareMonitor' }
    'off' { }
    default { $Provider }
}
do {
    $values = @{}
    $active = ''
    foreach ($ns in $providers) {
        try {
            $rows = Get-CimInstance -Namespace "root/$ns" -ClassName Sensor -Filter "SensorType='Temperature' OR SensorType='Power'" -OperationTimeoutSec 3
            $values = Get-SensorReadings $rows
            if ($values.Count) { $active = $ns; break }
        } catch { continue }
    }
    $output = if ($Report) { @{ provider = $active; readings = $values } } else { $values }
    [Console]::Out.WriteLine(($output | ConvertTo-Json -Compress))
    if (!$Once) { Start-Sleep -Seconds $(if ($values.Count) { 2 } else { 30 }) }
} until ($Once)
