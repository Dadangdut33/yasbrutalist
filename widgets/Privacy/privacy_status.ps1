$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Get-ActivePrivacyApps([string]$capability) {
    $apps = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $roots = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$capability",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$capability\NonPackaged"
    )
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        Get-ChildItem -Path $root -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.PSChildName -eq 'NonPackaged') { return }
            $props = Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue
            if (-not $props) { return }
            $start = 0L; $stop = 0L
            try { $start = [int64]$props.LastUsedTimeStart } catch {}
            try { $stop = [int64]$props.LastUsedTimeStop } catch {}
            if ($start -gt 0 -and $stop -eq 0) {
                $raw = $_.PSChildName
                $friendly = $raw
                if ($raw -like '*#*') {
                    $leaf = ($raw -split '#')[-1]
                    $friendly = [System.IO.Path]::GetFileNameWithoutExtension($leaf)
                } elseif ($raw -like '*_*') {
                    $friendly = ($raw -split '_')[0]
                    $dot = $friendly.LastIndexOf('.')
                    if ($dot -ge 0 -and $dot -lt $friendly.Length - 1) {
                        $friendly = $friendly.Substring($dot + 1)
                    }
                }
                if ($friendly -and $seen.Add($friendly)) {
                    $apps.Add($friendly)
                }
            }
        }
    }
    return @($apps)
}

$mic = @(Get-ActivePrivacyApps 'microphone')
$cam = @(Get-ActivePrivacyApps 'webcam')
$loc = @(Get-ActivePrivacyApps 'location')

function To-JsonArray([object[]]$arr) {
    if (-not $arr -or $arr.Count -eq 0) { return '[]' }
    $items = $arr | ForEach-Object { ConvertTo-Json -Compress ([string]$_) }
    return '[' + ($items -join ',') + ']'
}

'{"ok":true,"mic":' + (To-JsonArray $mic) + ',"cam":' + (To-JsonArray $cam) + ',"loc":' + (To-JsonArray $loc) + '}'
