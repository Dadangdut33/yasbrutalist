param(
    [string]$Scheme = 'scheme-tonal-spot',
    [string]$Mode = 'dark',
    [string]$Image = '',
    [int]$MonitorIndex = -1,
    [int]$MonitorX = 2147483647,
    [int]$MonitorY = 2147483647,
    [string]$ImageBase64 = '',
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

if ($ImageBase64) { $Image = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($ImageBase64)) }

function Get-MonitorWallpaper {
    param(
        [int]$Index = -1,
        [int]$X = 2147483647,
        [int]$Y = 2147483647
    )
    try {
        Add-Type -Path (Join-Path $PSScriptRoot '..\native\MatugenWallpaper.cs') -ErrorAction SilentlyContinue
        $wp = [YbMonitorWallpaper]::Get($Index, $X, $Y)
        if ($wp -and (Test-Path -LiteralPath $wp)) { return $wp }
    } catch {}
    try {
        $reg = (Get-ItemProperty 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue).WallPaper
        if ($reg -and (Test-Path -LiteralPath $reg)) { return $reg }
    } catch {}
    return ''
}

$matugen = (Get-Command matugen -ErrorAction SilentlyContinue).Source
if (-not $matugen) {
    $cargo = Join-Path $env:USERPROFILE '.cargo\bin\matugen.exe'
    if (Test-Path -LiteralPath $cargo) { $matugen = $cargo }
}

$wallpaper = if ($Image) {
    if (Test-Path -LiteralPath $Image -PathType Leaf) { $Image }
} else {
    Get-MonitorWallpaper -Index $MonitorIndex -X $MonitorX -Y $MonitorY
}

if ($Check) {
    ConvertTo-Json -Compress -InputObject @{
        ok        = $true
        available = [bool]$matugen
        path      = [string]$matugen
        wallpaper = [string]$wallpaper
    }
    exit 0
}

if (-not $matugen) {
    ConvertTo-Json -Compress -InputObject @{
        ok    = $false
        error = 'matugen was not found. Install it with: cargo install matugen'
    }
    exit 0
}

if (-not $wallpaper) {
    ConvertTo-Json -Compress -InputObject @{
        ok    = $false
        error = 'No active wallpaper image was found.'
    }
    exit 0
}

$raw = & $matugen image $wallpaper -m $Mode -t $Scheme --source-color-index 0 -j hex --dry-run 2>&1
if ($LASTEXITCODE -ne 0) {
    ConvertTo-Json -Compress -InputObject @{
        ok    = $false
        error = "matugen exited with code $LASTEXITCODE"
    }
    exit 0
}

$jsonText = ($raw | Where-Object { $_ -is [string] }) -join "`n"
$start = $jsonText.IndexOf('{')
if ($start -ge 0) { $jsonText = $jsonText.Substring($start) }
$parsed = $jsonText | ConvertFrom-Json

$effectiveMode = $Mode
if ($Mode -eq 'smart') {
    # Infer light vs dark from matugen's default surface luminance
    $surf = $parsed.colors.surface.default.color
    if ($surf -match '^#([0-9a-fA-F]{6})$') {
        $hex = $Matches[1]
        $r = [Convert]::ToInt32($hex.Substring(0, 2), 16)
        $g = [Convert]::ToInt32($hex.Substring(2, 2), 16)
        $b = [Convert]::ToInt32($hex.Substring(4, 2), 16)
        $lum = (0.2126 * $r + 0.7152 * $g + 0.0722 * $b) / 255.0
        $effectiveMode = if ($lum -gt 0.5) { 'light' } else { 'dark' }
    } else {
        $effectiveMode = 'dark'
    }
}

ConvertTo-Json -Depth 8 -Compress -InputObject @{
    ok      = $true
    image   = $wallpaper
    mode    = $effectiveMode
    scheme  = $Scheme
    matugen = $parsed
}
