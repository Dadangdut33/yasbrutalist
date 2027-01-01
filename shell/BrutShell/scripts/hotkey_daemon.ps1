param(
    [string]$Spec = '',
    [string]$BlockSpec = '',
    [ValidateSet('cursor', 'active', 'primary')][string]$ScreenMode = 'cursor',
    [switch]$IgnoreAdminPrompts
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\HotkeyDaemon.cs')

if ($Spec -match '(^|;)(clipboardPlus|wallpapers|launcher)=') {
    $ownerId = (Get-CimInstance -ClassName Win32_Process -Filter "ProcessId=$PID").ParentProcessId
    if ($ownerId -and (Get-Process -Id $ownerId).ProcessName -eq 'yasb') {
        [YbHotkeyDaemon]::ShellProcessId = $ownerId
    }
}

$entries = @($Spec -split ';' | Where-Object { $_ -and $_.Contains('=') })
$blocks = @($BlockSpec -split ';' | Where-Object { $_ -and $_.Trim() -ne '' })
[YbHotkeyDaemon]::Run($entries, $blocks, $ScreenMode, $IgnoreAdminPrompts.IsPresent)
