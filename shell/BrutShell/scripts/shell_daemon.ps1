param(
    [Parameter(Mandatory = $true)][string]$CommandFile
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$nativeDir = Join-Path $PSScriptRoot '..\native'
Add-Type -Path @(
    (Join-Path $nativeDir 'ShellDaemon.cs'),
    (Join-Path $nativeDir 'ShellDaemon.Window.cs'),
    (Join-Path $nativeDir 'ShellDaemon.Activity.cs'),
    (Join-Path $nativeDir 'ShellDaemon.Ime.cs'),
    (Join-Path $nativeDir 'ShellDaemon.Everything.cs'),
    (Join-Path $nativeDir 'ShellDaemon.Input.cs'),
    (Join-Path $nativeDir 'ShellDaemon.Wallpaper.cs')
)

$dir = Split-Path -Parent $CommandFile
$soundsDir = Join-Path $PSScriptRoot "..\sounds"
[YbShellDaemon]::RunLoop($dir, $CommandFile, $soundsDir)
