# Diagnose Everything 1.4 / 1.5a IPC connectivity, version, index DB status, service & optional live test query.
param(
    [string]$Query = ""
)
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\EverythingNative.cs')

$v14 = ""; $db14 = $false; $ok14 = $false
$found14 = [EverythingDiag]::ProbeWindow("EVERYTHING_TASKBAR_NOTIFICATION", [ref]$v14, [ref]$db14, [ref]$ok14)
$v15 = ""; $db15 = $false; $ok15 = $false
$found15 = [EverythingDiag]::ProbeWindow("EVERYTHING_TASKBAR_NOTIFICATION_(1.5a)", [ref]$v15, [ref]$db15, [ref]$ok15)

$state = "offline"
$connected = $false
$instance = "None"
$version = ""
$dbLoaded = $false
$activeClass = ""
$sdkCompatible = $false

if ($ok14) {
    $state = "connected"
    $connected = $true
    $instance = "Default (1.4 / 1.5)"
    $version = $v14
    $dbLoaded = $db14
    $activeClass = "EVERYTHING_TASKBAR_NOTIFICATION"
    $sdkCompatible = $true
} elseif ($ok15) {
    $state = "connected_15a"
    $connected = $true
    $instance = "1.5a (Alpha instance)"
    $version = $v15
    $dbLoaded = $db15
    $activeClass = "EVERYTHING_TASKBAR_NOTIFICATION_(1.5a)"
    $sdkCompatible = $false
} elseif ($found14 -or $found15) {
    $state = "unresponsive"
    $instance = if ($found14) { "Default (1.4 / 1.5)" } else { "1.5a (Alpha instance)" }
}

$procs = @(Get-Process -Name "Everything*" -ErrorAction SilentlyContinue)
$exePath = ""
foreach ($p in $procs) {
    if ($p.Path) { $exePath = $p.Path; break }
}
$svcState = "Not installed"
foreach ($sn in "Everything", "Everything (1.5a)") {
    $sv = Get-Service -Name $sn -ErrorAction SilentlyContinue
    if ($sv) { $svcState = $sv.Status.ToString(); if ($sv.Status -eq "Running") { break } }
}
$yasbDll = Test-Path "C:\Program Files\YASB\lib\Everything64.dll"

$testOk = $false; $testHits = 0; $testMs = 0; $testSample = @()
if ($Query -and $activeClass) {
    $hits = 0; [long]$ms = 0; [string[]]$samp = @()
    $testOk = [EverythingDiag]::TestQuery($activeClass, $Query, [ref]$hits, [ref]$ms, [ref]$samp)
    $testHits = $hits; $testMs = $ms; $testSample = @($samp)
}

$summary = if ($state -eq "connected") {
    "Connected to Everything v$version. Instant file search is active in the Launcher."
} elseif ($state -eq "connected_15a") {
    "Everything 1.5a (v$version) is running in its alpha named instance. YASB's built-in Everything64.dll only sees default 1.4 instances, so Yasbrutalist connects directly via native 1.5a IPC."
} elseif ($state -eq "unresponsive") {
    "Everything window was found ($instance), but its IPC did not respond. Check if Everything is running elevated as administrator while YASB is non-elevated."
} elseif ($procs.Count -gt 0) {
    "An Everything process is running, but its tray/IPC window isn't exposed. Make sure Everything UI is open or running in the system tray."
} else {
    "Everything is not running. Start Everything (1.4 or 1.5a) to enable instant indexed file search, or switch to Disk search."
}

@{
    state = $state
    connected = $connected
    instance = $instance
    version = $version
    dbLoaded = $dbLoaded
    sdkCompatible = $sdkCompatible
    bridgeActive = $connected
    yasbDll = $yasbDll
    processRunning = ($procs.Count -gt 0)
    exePath = $exePath
    serviceState = $svcState
    summary = $summary
    testQuery = $Query
    testOk = $testOk
    testHits = $testHits
    testMs = $testMs
    testSample = $testSample
} | ConvertTo-Json -Compress -Depth 3
