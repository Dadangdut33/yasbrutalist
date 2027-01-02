param(
    [Parameter(Mandatory = $true)][string]$CommandFile
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$nativeDir = Join-Path $PSScriptRoot '..\native'
Add-Type -Path @(
    (Join-Path $nativeDir 'BackdropDaemon.cs'),
    (Join-Path $nativeDir 'BackdropDaemon.Window.cs'),
    (Join-Path $nativeDir 'BackdropDaemon.Activity.cs'),
    (Join-Path $nativeDir 'BackdropDaemon.Ime.cs'),
    (Join-Path $nativeDir 'BackdropDaemon.Everything.cs'),
    (Join-Path $nativeDir 'BackdropDaemon.Input.cs')
)

$dir = Split-Path -Parent $CommandFile
$soundsDir = Join-Path $PSScriptRoot "..\sounds"
[YbBackdropDaemon]::RunLoop($dir, $CommandFile, $soundsDir)
