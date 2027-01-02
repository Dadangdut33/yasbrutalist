# Exercise the actual C# decision functions without installing hooks or sending keys.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$widgets = Join-Path $PSScriptRoot '..\widgets'
$shell = Join-Path $PSScriptRoot '..\shell'
$nativeDir = Join-Path $shell 'BrutShell\native'
foreach ($csName in 'HotkeyDaemon.cs', 'WinVAdmin.cs') {
    Add-Type -Path (Join-Path $nativeDir $csName)
}
$shellDaemonParts = @(
    'ShellDaemon.cs',
    'ShellDaemon.Window.cs',
    'ShellDaemon.Activity.cs',
    'ShellDaemon.Ime.cs',
    'ShellDaemon.Everything.cs',
    'ShellDaemon.Input.cs',
    'ShellDaemon.Wallpaper.cs'
) | ForEach-Object { Join-Path $nativeDir $_ }
Add-Type -Path $shellDaemonParts

# Test the image sampler without writing any Windows personalization settings.
Add-Type -AssemblyName System.Drawing
$samplePath = Join-Path ([IO.Path]::GetTempPath()) ("accent-" + [guid]::NewGuid() + ".png")
$sample = [Drawing.Bitmap]::new(48, 48)
try {
    $graphics = [Drawing.Graphics]::FromImage($sample)
    try { $graphics.Clear([Drawing.Color]::FromArgb(40, 100, 190)) } finally { $graphics.Dispose() }
    $sample.Save($samplePath, [Drawing.Imaging.ImageFormat]::Png)
    [byte]$red = 0
    [byte]$green = 0
    [byte]$blue = 0
    if (![YbShellDaemon]::ExtractWallpaperAccentRgb($samplePath, [ref]$red, [ref]$green, [ref]$blue) -or
        $blue -le $green -or $green -le $red) { throw 'Wallpaper accent should be blue' }
} finally {
    $sample.Dispose()
    Remove-Item -LiteralPath $samplePath -ErrorAction SilentlyContinue
}

# SendInput rejects an incorrect native union size, even if the key fields are correct.
$clipCsPath = Join-Path $widgets 'Clipboard\ClipboardNative.cs'
$shellDaemonInputCsPath = Join-Path $nativeDir 'ShellDaemon.Input.cs'
$bridge = Get-Content -Raw -Encoding UTF8 -LiteralPath $clipCsPath
# Compile the real paste loops against simulated focus, clipboard and keyboard
# state. No desktop input or clipboard data is touched by these scenarios.
foreach ($pair in @(@("YbClipNative", "Paste", $bridge), @("YbShellDaemon", "PasteToTarget", (Get-Content -Raw -Encoding UTF8 -LiteralPath $shellDaemonInputCsPath)))) {
    $code = $pair[2]
    $from = $code.IndexOf("using System;")
    $until = $code.LastIndexOf("}")
    $code = $code.Substring($from, $until - $from).Replace($pair[0], "Mock" + $pair[0])
    $code = $code.Replace("static bool PasteToTarget(", "public static bool PasteToTarget(")
    $code = $code.Replace("GetForegroundWindow().ToInt64()", "TestWindow().ToInt64()").Replace("IntPtr fg = GetForegroundWindow();", "IntPtr fg = TestWindow();")
    $code = $code.Replace("GetClipboardSequenceNumber() != sequence", "Sequence != sequence")
    $code = $code.Replace("GetAsyncKeyState(", "TestKey(").Replace("extern short TestKey(", "extern short GetAsyncKeyState(")
    $code = $code.Replace("return SendInput(4,", "return TestSend(4,")
    $code += @"
    public static uint Sequence = 42;
    public static int Frames, Sent;
    static IntPtr TestWindow() { return ++Frames < 3 ? IntPtr.Zero : new IntPtr(100); }
    static short TestKey(int k) { return (short)(k == 13 && Frames < 5 ? -1 : 0); }
    static uint TestSend(uint n, INPUT[] keys, int size) { Sent++; return n; }
}
"@
    $mock = Add-Type -TypeDefinition $code -PassThru | Where-Object { $_.Name -eq ("Mock" + $pair[0]) }
    $method = $pair[1]
    if (-not $mock::$method(100,42,0) -or $mock::Frames -lt 5 -or $mock::Sent -ne 1) { throw "Paste must wait for focus and key release" }
    if ($mock::$method(101,42,0) -or $mock::$method(100,43,0) -or $mock::Sent -ne 1) { throw "Paste must respect focus and clipboard changes" }
}

Add-Type -Path $clipCsPath
$inputType = [YbClipNative].GetNestedType('INPUT', [Reflection.BindingFlags]::NonPublic)
$size = [Runtime.InteropServices.Marshal]::SizeOf([Activator]::CreateInstance($inputType))
$offset = [Runtime.InteropServices.Marshal]::OffsetOf($inputType, 'keyboard').ToInt32()
$expected = if ([IntPtr]::Size -eq 8) { 40 } else { 28 }
if ($size -ne $expected -or $offset -ne [IntPtr]::Size) { throw "Invalid INPUT layout ($size, $offset)" }
# Exercise clipboard_bridge.ps1's Paste overload and shell_daemon.ps1's C# compilation
if ([YbClipNative]::Paste(0, 0, 25) -or [YbClipNative]::Paste([Int32]::MaxValue, 0, 25)) {
    throw 'Paste(delay) should reject a missing or mismatched foreground window'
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

# Regression tests for overridden/blocked Win+* shortcuts and stale-modifier recovery:
# 1. Holding Win (even 200ms+ or when OS GetAsyncKeyState returns 0 because of another hook/game)
#    must still block and trigger Win+Space / Win+V, and auto-repeat must NOT double-fire consumed keys.
# 2. A desktop switch (Lock/Unlock/UAC via RequestHookStateReset) or genuinely abandoned modifier (>1.5s
#    with no repeat and OS reporting up) must clear stale Win so plain Space/Y never fire spuriously.
# MatchKey only sees hook events. Force every tested binding through the hook
# so a free Win+Y on a clean runner cannot take the RegisterHotKey path.
$registered = [YbHotkeyDaemon]::Configure(
    @('quickDeck=win+space', 'clipboardPlus=win+v', 'wallpapers=win+y'),
    @('win+space', 'win+v', 'win+w', 'win+y')
)
if ($registered.Count) { throw 'Reset tests require all shortcuts to use the keyboard hook' }
$t0 = 10000
$osZero = [Func[uint32]]{ return [uint32]0 }
$osWin = [Func[uint32]]{ return [uint32]8 }
[string]$a = ''; [bool]$m = $false
if ([YbHotkeyDaemon]::MatchKey(0x5B, $true, $t0, [ref]$a, [ref]$m)) { throw 'Win down must not be consumed' }
# 250ms later, even if OS GetAsyncKeyState reports 0, Win+V MUST still be blocked and trigger clipboardPlus.
[YbHotkeyDaemon]::ReconcileState(0x56, $true, $osZero, $t0 + 250)
if (-not [YbHotkeyDaemon]::MatchKey(0x56, $true, $t0 + 250, [ref]$a, [ref]$m) -or $a -ne 'clipboardPlus' -or -not $m) {
    throw "Win+V must trigger and block even at +250ms when OS async state is 0 (a=$a m=$m)"
}
# Auto-repeat of consumed V 300ms later MUST stay suppressed (action must be empty, still consumed).
[YbHotkeyDaemon]::ReconcileState(0x56, $true, $osZero, $t0 + 550)
if (-not [YbHotkeyDaemon]::MatchKey(0x56, $true, $t0 + 550, [ref]$a, [ref]$m) -or [string]$a -ne '' -or $m) {
    throw "Consumed V auto-repeat must not double-fire (a=$a m=$m)"
}
if (-not [YbHotkeyDaemon]::MatchKey(0x56, $false, $t0 + 600, [ref]$a, [ref]$m)) { throw 'V key-up must be consumed' }
# Block-only Win+W must also block at +800ms even if OS async state is 0.
[YbHotkeyDaemon]::ReconcileState(0x57, $true, $osZero, $t0 + 800)
if (-not [YbHotkeyDaemon]::MatchKey(0x57, $true, $t0 + 800, [ref]$a, [ref]$m) -or [string]$a -ne '' -or -not $m) {
    throw "Block-only Win+W must still block at +800ms (a=$a m=$m)"
}
if (-not [YbHotkeyDaemon]::MatchKey(0x57, $false, $t0 + 850, [ref]$a, [ref]$m)) { throw 'W key-up must be consumed' }
# Holding Win continuously with hardware repeats keeps Win alive past 2s even when OS async state is 0.
[void][YbHotkeyDaemon]::MatchKey(0x5B, $true, $t0 + 1800, [ref]$a, [ref]$m)
[YbHotkeyDaemon]::ReconcileState(0x20, $true, $osZero, $t0 + 2100)
if (-not [YbHotkeyDaemon]::MatchKey(0x20, $true, $t0 + 2100, [ref]$a, [ref]$m) -or $a -ne 'quickDeck' -or -not $m) {
    throw "Win+Space must work while Win auto-repeats (a=$a m=$m)"
}
# Simulate missed Space key-up AND missed Win key-up (3000ms later, no repeats, OS reports UP).
[YbHotkeyDaemon]::ReconcileState(0x20, $true, $osZero, $t0 + 5100)
if ([YbHotkeyDaemon]::MatchKey(0x20, $true, $t0 + 5100, [ref]$a, [ref]$m) -or [string]$a -ne '') {
    throw "Plain Space after abandoned Win+Space must pass through (a=$a)"
}
[void][YbHotkeyDaemon]::MatchKey(0x20, $false, $t0 + 5150, [ref]$a, [ref]$m)
# Desktop switch / elevation boundary reset clears stale Win immediately.
[void][YbHotkeyDaemon]::MatchKey(0x5B, $true, $t0 + 5200, [ref]$a, [ref]$m)
[YbHotkeyDaemon]::RequestHookStateReset()
[YbHotkeyDaemon]::ReconcileState(0x59, $true, $osWin, $t0 + 5250)
if ([YbHotkeyDaemon]::MatchKey(0x59, $true, $t0 + 5250, [ref]$a, [ref]$m) -or [string]$a -ne '') {
    throw "Plain Y after desktop-switch reset must pass through (a=$a)"
}
[void][YbHotkeyDaemon]::MatchKey(0x59, $false, $t0 + 5280, [ref]$a, [ref]$m)
# Real Win+Space and Win+Y continue working cleanly afterward.
[void][YbHotkeyDaemon]::MatchKey(0x5B, $true, $t0 + 5300, [ref]$a, [ref]$m)
[YbHotkeyDaemon]::ReconcileState(0x20, $true, $osWin, $t0 + 5400)
if (-not [YbHotkeyDaemon]::MatchKey(0x20, $true, $t0 + 5400, [ref]$a, [ref]$m) -or $a -ne 'quickDeck' -or -not $m) {
    throw 'Win+Space must recover cleanly after reset'
}
[void][YbHotkeyDaemon]::MatchKey(0x20, $false, $t0 + 5450, [ref]$a, [ref]$m)
[YbHotkeyDaemon]::ReconcileState(0x59, $true, $osWin, $t0 + 5500)
if (-not [YbHotkeyDaemon]::MatchKey(0x59, $true, $t0 + 5500, [ref]$a, [ref]$m) -or $a -ne 'wallpapers' -or -not $m) {
    throw 'Win+Y must recover cleanly after reset'
}
[void][YbHotkeyDaemon]::MatchKey(0x59, $false, $t0 + 5550, [ref]$a, [ref]$m)
[void][YbHotkeyDaemon]::MatchKey(0x5B, $false, $t0 + 5600, [ref]$a, [ref]$m)

# Verify the non-elevated end of the handshake without a UAC prompt. Only
# numeric chord codes cross the boundary; action names stay in this process.
$flags = [Reflection.BindingFlags]'NonPublic, Static'
$startChannel = [YbHotkeyDaemon].GetMethod('StartClipboardChannel', $flags)
$adminKeysField = [YbHotkeyDaemon].GetField('_adminKeys', $flags)
$null = [YbHotkeyDaemon]::Configure(@('clipboardPlus=f12'), @('f12'))
if ($startChannel.Invoke($null, $null) -ne 0) { throw 'Unmodified shortcut enabled the elevated helper' }

$null = [YbHotkeyDaemon]::Configure(@('clipboardPlus=win+v', 'custom:example=ctrl+shift+e'), @('win+v', 'ctrl+shift+e'))
if ($startChannel.Invoke($null, $null) -ne $PID) { throw 'Modified hooked shortcuts did not create a channel' }
$adminMap = $adminKeysField.GetValue($null)
if ($adminMap.Count -ne 2) { throw "Expected 2 admin shortcut codes, got $($adminMap.Count)" }
$winVCode = (8 -shl 16) -bor 0x56
$customCode = (6 -shl 16) -bor 0x45
if ($adminMap[$winVCode] -ne 'clipboardPlus' -or $adminMap[$customCode] -ne 'custom:example') {
    throw 'Unexpected numeric chord mapping in _adminKeys'
}
$queue = [YbHotkeyDaemon].GetField('_pending', $flags).GetValue($null)
$active = [Threading.EventWaitHandle]::OpenExisting("Local\Yasbrutalist.WinV.$PID.Active")
$pressWinV = [Threading.EventWaitHandle]::OpenExisting("Local\Yasbrutalist.WinV.$PID.Pressed.$winVCode")
$pressCustom = [Threading.EventWaitHandle]::OpenExisting("Local\Yasbrutalist.WinV.$PID.Pressed.$customCode")
try {
    $active.Set() | Out-Null
    foreach ($pair in @(@($pressWinV, 'clipboardPlus'), @($pressCustom, 'custom:example'))) {
        $pair[0].Set() | Out-Null
        [string]$request = ''
        if (!$queue.TryTake([ref]$request, 1500) -or $request -ne $pair[1]) {
            throw "Shortcut code did not reach action queue for $($pair[1])"
        }
        if ($queue.TryTake([ref]$request, 100)) { throw "Duplicate event for $($pair[1])" }
    }
} finally {
    $active.Reset() | Out-Null
    $pressWinV.Dispose()
    $pressCustom.Dispose()
    $active.Dispose()
}

$escapeJson = [YbHotkeyDaemon].GetMethod('EscapeJson', $flags)
$escaped = $escapeJson.Invoke($null, @("Game `"A`"\B`n`t"))
if ($escaped -ne 'Game \"A\"\\B\n\t') { throw "Unexpected JSON escape: $escaped" }

$isUserApp = [YbHotkeyDaemon].GetMethod('IsUserAppWindow', $flags)
$outArgs = [object[]]@([IntPtr]::Zero, 0, '')
if ($isUserApp.Invoke($null, $outArgs)) { throw 'Null window accepted as user app' }

# Verify out-of-context foreground, switch-end, and restore hooks register and unhook cleanly.
$winEventDelegate = [YbHotkeyDaemon].GetNestedType('WinEventProc')
$noop = [Delegate]::CreateDelegate($winEventDelegate, [YbHotkeyDaemon].GetMethod('OnForegroundEvent', $flags))
foreach ($range in @(@(3, 3), @(21, 23), @(0x0020, 0x0020))) {
    $hookHandle = [YbHotkeyDaemon]::SetWinEventHook($range[0], $range[1], [IntPtr]::Zero, $noop, 0, 0, 2)
    if ($hookHandle -eq [IntPtr]::Zero) { throw "SetWinEventHook($($range[0])..$($range[1])) failed" }
    if (![YbHotkeyDaemon]::UnhookWinEvent($hookHandle)) { throw "UnhookWinEvent($($range[0])..$($range[1])) failed" }
}

# Verify -IgnoreAdminPrompts skips scheduling foreground elevation checks entirely.
$ignoreField = [YbHotkeyDaemon].GetField('_ignoreAdminPrompts', $flags)
$fgTimerField = [YbHotkeyDaemon].GetField('_fgTimer', $flags)
$scheduleFg = [YbHotkeyDaemon].GetMethod('ScheduleForegroundCheck', $flags)
$ignoreField.SetValue($null, $true)
try {
    $scheduleFg.Invoke($null, @([IntPtr]12345))
    if ($null -ne $fgTimerField.GetValue($null)) { throw 'ScheduleForegroundCheck created timer while ignored' }
} finally {
    $ignoreField.SetValue($null, $false)
}
$daemonSrc = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $shell 'BrutShell\scripts\hotkey_daemon.ps1')
$daemonCs = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $nativeDir 'HotkeyDaemon.cs')
if ($daemonSrc -notmatch '\[switch\]\$IgnoreAdminPrompts' -or $daemonCs -notmatch 'if \(!_ignoreAdminPrompts\)') {
    throw 'hotkey_daemon.ps1 / HotkeyDaemon.cs missing -IgnoreAdminPrompts hook guard'
}

$null = [YbHotkeyDaemon]::Configure(@(), @())
if ($adminKeysField.GetValue($null).Count -ne 0) { throw 'Configure did not clear _adminKeys' }

$helperPath = Join-Path $shell 'BrutShell\scripts\win_v_admin.ps1'
# Use an owner with no active channel so a regression can never request elevation.
foreach ($bad in @('bad', '0', '99999999', '65537', '524374,0')) {
    $rejected = $false
    try {
        & $helperPath -OwnerId 2147483647 -Keys $bad -Mode Start
    } catch {
        $rejected = if ($bad -in @('bad', '99999999')) {
            $_.Exception -is [System.Management.Automation.ParameterBindingException]
        } else {
            $_.Exception.Message -eq 'Invalid shortcut code'
        }
    }
    if (-not $rejected) { throw "win_v_admin.ps1 accepted invalid -Keys '$bad'" }
}

foreach ($overlayPath in @((Join-Path $widgets 'ClipboardPlus\ClipboardPlusOverlay.qml'), (Join-Path $shell 'BrutShell\overlays\ShortcutAdminWindow.qml'))) {
    $overlay = Get-Content -LiteralPath $overlayPath -Raw
    if ($overlay -notmatch '(?m)^\s*title: "([^"]+)"' -or ![YbShellDaemon]::IsShellOverlay($Matches[1])) {
        throw "$overlayPath would be treated as a fullscreen application"
    }
}
if ([YbShellDaemon]::IsShellOverlay('Fullscreen game')) { throw 'Ordinary app excluded' }
foreach ($exe in 'ShareX.exe', 'ScreenClippingHost.exe', 'SnippingTool.exe', 'SnippingToolHost.exe', 'ScreenSketch.exe') {
    if (![YbShellDaemon]::IsCaptureOverlay("C:\Apps\$($exe.ToUpperInvariant())")) { throw "Capture overlay counted as fullscreen: $exe" }
}
foreach ($exe in '', 'game.exe', 'ShareX-viewer.exe', 'C:\ShareX.exe\game.exe') {
    if ([YbShellDaemon]::IsCaptureOverlay($exe)) { throw "Ordinary fullscreen app excluded: $exe" }
}
if (![YbShellDaemon]::IsOwnShellExe('C:\Program Files\YASB\yasb.exe') -or ![YbShellDaemon]::IsOwnShellExe('YASB.EXE')) {
    throw 'YASB host process must be excluded from fullscreen bar hiding'
}
if ([YbShellDaemon]::IsOwnShellExe('C:\Games\game.exe') -or [YbShellDaemon]::IsOwnShellExe('')) {
    throw 'Ordinary app misclassified as YASB host'
}
# Verify no-handle foreground app fallback (anti-cheat / PPL process name & window title fallback)
$selfProcName = [YbShellDaemon]::ResolveProcessName([uint32]$PID)
if ([string]::IsNullOrWhiteSpace($selfProcName)) { throw 'ResolveProcessName failed for current PID' }
[string]$aid = ''; [string]$aname = ''; [string]$apath = ''
if (![YbShellDaemon]::ResolveAppIdentity('', 'GenshinImpact', 'Genshin Impact', [ref]$aid, [ref]$aname, [ref]$apath) -or $aid -ne 'genshinimpact' -or $aname -ne 'GenshinImpact' -or $apath -ne '') {
    throw "No-handle process name fallback failed: id=$aid name=$aname path=$apath"
}
if (![YbShellDaemon]::ResolveAppIdentity('', '', 'Protected Game', [ref]$aid, [ref]$aname, [ref]$apath) -or $aid -ne 'win-protected-game' -or $aname -ne 'Protected Game') {
    throw "Window title fallback failed: id=$aid name=$aname"
}
if ([YbShellDaemon]::ResolveAppIdentity('', 'yasb', 'Yasbrutalist', [ref]$aid, [ref]$aname, [ref]$apath)) {
    throw 'Excluded shell process must not be tracked as an app'
}
# Verify SystemQuick.cs compiles cleanly and queries display topology & accessibility state without side effects
Add-Type -Path (Join-Path $nativeDir 'SystemQuick.cs')
$topo = [YbSystemQuick]::GetDisplayTopology()
if ($topo -notin @('internal', 'clone', 'extend', 'external')) { throw "Unexpected display topology: $topo" }
$null = [YbSystemQuick]::GetStickyKeys()
$null = [YbSystemQuick]::GetColorFilters()
$null = [YbSystemQuick]::GetMonoAudio()
$null = [YbSystemQuick]::GetAirplaneOsState()
Write-Output 'Shortcut and fullscreen overlay tests passed'
