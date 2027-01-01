param(
    [int]$HideOsd = 0,
    [int]$VolumeKeys = 0,
    [int]$HideToasts = 0
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\NativeSuppress.cs')

$ownerId = 0
if ($VolumeKeys) {
    $ownerId = (Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId
}
[YbNativeSuppress]::Run($HideOsd -ne 0, $HideToasts -ne 0, [int]$ownerId)
