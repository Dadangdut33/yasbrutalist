param(
    [string]$Scheme = 'scheme-tonal-spot',
    [string]$Mode = 'dark',
    [string]$Image = '',
    [int]$MonitorIndex = -1,
    [int]$MonitorX = 2147483647,
    [int]$MonitorY = 2147483647,
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Get-MonitorWallpaper {
    param(
        [int]$Index = -1,
        [int]$X = 2147483647,
        [int]$Y = 2147483647
    )
    try {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
[StructLayout(LayoutKind.Sequential)] public struct YbWallRect { public int Left, Top, Right, Bottom; }
[ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IYbDesktopWallpaper {
    void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID, [MarshalAs(UnmanagedType.LPWStr)] string wallpaper);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetMonitorDevicePathAt(uint monitorIndex);
    uint GetMonitorDevicePathCount();
    YbWallRect GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitorID);
}
[ComImport, Guid("C2CF3110-460E-4fc1-B9D0-8A1C0C9CC4BD")] public class YbDesktopWallpaperClass {}
public static class YbMonitorWallpaper {
    public static string Get(int monitorIndex, int targetX, int targetY) {
        var desktop = (IYbDesktopWallpaper)new YbDesktopWallpaperClass();
        uint count = desktop.GetMonitorDevicePathCount();
        if (count == 0) return "";
        if (targetX != int.MaxValue && targetY != int.MaxValue) {
            for (uint i = 0; i < count; i++) {
                string id = desktop.GetMonitorDevicePathAt(i);
                YbWallRect r = desktop.GetMonitorRECT(id);
                if (r.Left == targetX && r.Top == targetY) return desktop.GetWallpaper(id);
            }
        }
        if (monitorIndex >= 0 && monitorIndex < (int)count) {
            string id = desktop.GetMonitorDevicePathAt((uint)monitorIndex);
            return desktop.GetWallpaper(id);
        }
        for (uint i = 0; i < count; i++) {
            string id = desktop.GetMonitorDevicePathAt(i);
            YbWallRect r = desktop.GetMonitorRECT(id);
            if (r.Left == 0 && r.Top == 0) return desktop.GetWallpaper(id);
        }
        return desktop.GetWallpaper(desktop.GetMonitorDevicePathAt(0));
    }
}
"@ -ErrorAction SilentlyContinue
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

$wallpaper = if ($Image -and (Test-Path -LiteralPath $Image)) { $Image } else { Get-MonitorWallpaper -Index $MonitorIndex -X $MonitorX -Y $MonitorY }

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
