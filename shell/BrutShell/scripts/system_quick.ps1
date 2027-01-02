param(
    [ValidateSet('query', 'setDisplay', 'setAccessibility')][string]$Action = 'query',
    [string]$Mode = '',
    [string]$Feature = '',
    [int]$Enable = 0
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\SystemQuick.cs')

$acted = $true
if ($Action -eq 'setDisplay') {
    $acted = [YbSystemQuick]::SetDisplayTopology($Mode)
    if ($acted) { Start-Sleep -Milliseconds 180 }
} elseif ($Action -eq 'setAccessibility') {
    $acted = [YbSystemQuick]::SetAccessibility($Feature, ($Enable -ne 0))
    if ($acted) { Start-Sleep -Milliseconds 120 }
}

$out = [ordered]@{
    ok            = $acted
    display       = [YbSystemQuick]::GetDisplayTopology()
    airplaneOs    = [YbSystemQuick]::GetAirplaneOsState()
    accessibility = [ordered]@{
        magnifier    = [YbSystemQuick]::GetMagnifier()
        narrator     = [YbSystemQuick]::GetNarrator()
        colorFilters = [YbSystemQuick]::GetColorFilters()
        liveCaptions = [YbSystemQuick]::GetLiveCaptions()
        monoAudio    = [YbSystemQuick]::GetMonoAudio()
        voiceAccess  = [YbSystemQuick]::GetVoiceAccess()
        stickyKeys   = [YbSystemQuick]::GetStickyKeys()
    }
}
ConvertTo-Json -Compress -Depth 4 -InputObject $out
