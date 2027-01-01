param(
    [Parameter(Mandatory = $true)][string]$CommandFile
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\BackdropDaemon.cs')

$dir = Split-Path -Parent $CommandFile
$soundsDir = Join-Path $PSScriptRoot "..\sounds"
[YbBackdropDaemon]::RunLoop($dir, $CommandFile, $soundsDir)
