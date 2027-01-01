param(
    [Parameter(Mandatory = $true)][string]$Title,
    [ValidateSet('none', 'blur', 'acrylic', 'mica', 'mica_alt')][string]$Mode = 'none',
    [int]$Dark = 0,
    [int]$Alpha = -1,
    [switch]$Square
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\Backdrop.cs')

$applied = $false
try {
    $applied = [YbDwmBackdrop]::Apply($Title, $Mode, $Dark, $Alpha, $Square.IsPresent)
} catch {}

ConvertTo-Json -Compress -InputObject @{
    ok      = $true
    applied = [bool]$applied
    mode    = $Mode
}
