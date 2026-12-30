# Exercise the actual C# decision functions without installing hooks or sending keys.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$widgets = Join-Path $PSScriptRoot '..\widgets'
foreach ($name in 'hotkey', 'backdrop') {
    $file = Join-Path $widgets "BrutShell\$($name)_daemon.ps1"
    $source = Get-Content -Raw -Encoding UTF8 -LiteralPath $file
    $start = $source.IndexOf('using System;')
    $end = $source.IndexOf("`n}", $start) + 2
    Add-Type -TypeDefinition $source.Substring($start, $end - $start)
}

function Assert-ShortcutEvent([uint32]$Key, [bool]$Down, [bool]$Consume, [string]$Action = '', [bool]$Mask = $false) {
    [string]$actualAction = ''
    [bool]$actualMask = $false
    $actual = [YbHotkeyDaemon]::MatchKey($Key, $Down, [ref]$actualAction, [ref]$actualMask)
    if ($actual -ne $Consume -or [string]$actualAction -ne $Action -or $actualMask -ne $Mask) {
        throw "Unexpected result for VK $Key down=$Down consumed=$actual action=$actualAction mask=$actualMask"
    }
}

$registered = [YbHotkeyDaemon]::Configure(@('clipboardPlus=win+v'), @('Win+V', 'Win+W', 'Alt+Space'))
if ($registered.Count) { throw 'Explicit blocks must have a single interception path' }
foreach ($win in 0x5B, 0x5C) {
    Assert-ShortcutEvent $win $true $false
    Assert-ShortcutEvent 0x56 $true $true 'clipboardPlus' $true
    Assert-ShortcutEvent 0x56 $true $true
    Assert-ShortcutEvent $win $false $false
    Assert-ShortcutEvent 0x56 $true $true
    Assert-ShortcutEvent 0x56 $false $true
    Assert-ShortcutEvent 0x56 $true $false
    Assert-ShortcutEvent 0x56 $false $false
}
# Holding a movement key before Win must leave the game a matching release.
Assert-ShortcutEvent 0x57 $true $false
Assert-ShortcutEvent 0x5B $true $false
Assert-ShortcutEvent 0x57 $true $false
Assert-ShortcutEvent 0x57 $false $false
Assert-ShortcutEvent 0x57 $true $true '' $true
Assert-ShortcutEvent 0x57 $false $true
# Shift+Win+V is a different combination.
Assert-ShortcutEvent 0xA0 $true $false
Assert-ShortcutEvent 0x56 $true $false
Assert-ShortcutEvent 0x56 $false $false
Assert-ShortcutEvent 0xA0 $false $false
Assert-ShortcutEvent 0x5B $false $false
Assert-ShortcutEvent 0xA4 $true $false
Assert-ShortcutEvent 0x20 $true $true
Assert-ShortcutEvent 0x20 $false $true
Assert-ShortcutEvent 0xA4 $false $false

$overlay = Get-Content -LiteralPath (Join-Path $widgets 'ClipboardPlus\ClipboardPlusOverlay.qml') -Raw
if ($overlay -notmatch '(?m)^\s*title: "([^"]+)"' -or ![YbBackdropDaemon]::IsShellOverlay($Matches[1])) {
    throw 'Clipboard+ would be treated as a fullscreen application'
}
if ([YbBackdropDaemon]::IsShellOverlay('Fullscreen game')) { throw 'Ordinary app excluded' }
Write-Output 'Shortcut and fullscreen overlay tests passed'
