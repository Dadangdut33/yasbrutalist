param(
    [string]$InstallDir = "",
    [string]$DataRoot = "",
    [string]$Action = "inspect",
    [string]$OpenPath = ""
)

$ErrorActionPreference = "SilentlyContinue"
$ProgressPreference = "SilentlyContinue"

if (-not $InstallDir) {
    $InstallDir = Join-Path $env:USERPROFILE ".config\yasb"
}
$BackupRoot = if ($env:LOCALAPPDATA) {
    Join-Path $env:LOCALAPPDATA "Yasbrutalist\backups"
} else {
    Join-Path $env:USERPROFILE ".local\share\yasbrutalist\backups"
}

if ($Action -eq "open" -and $OpenPath) {
    if (Test-Path $OpenPath) {
        if ((Get-Item $OpenPath).PSIsContainer) {
            Start-Process explorer.exe -ArgumentList "`"$OpenPath`""
        } else {
            Start-Process explorer.exe -ArgumentList "/select,`"$OpenPath`""
        }
        [ordered]@{ ok = $true; opened = $OpenPath } | ConvertTo-Json -Compress
    } else {
        $parent = Split-Path -Parent $OpenPath
        if ($parent -and (Test-Path $parent)) {
            Start-Process explorer.exe -ArgumentList "`"$parent`""
            [ordered]@{ ok = $true; opened = $parent } | ConvertTo-Json -Compress
        } else {
            [ordered]@{ ok = $false; error = "Path does not exist: $OpenPath" } | ConvertTo-Json -Compress
        }
    }
    exit 0
}

function Find-Tool([string]$name) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return ""
}

function Get-ToolVersion([string]$exe, [string[]]$argsList) {
    if (-not $exe) { return "" }
    try {
        $out = & $exe @argsList 2>&1 | Select-Object -First 1
        return ([string]$out).Trim()
    } catch {
        return ""
    }
}

function Format-Bytes([long]$bytes) {
    if ($bytes -lt 1024) { return "$bytes B" }
    if ($bytes -lt 1MB) { return ("{0:N1} KB" -f ($bytes / 1KB)) }
    if ($bytes -lt 1GB) { return ("{0:N1} MB" -f ($bytes / 1MB)) }
    return ("{0:N2} GB" -f ($bytes / 1GB))
}

# OS / DWM info
$osVer = [Environment]::OSVersion.Version
$regVer = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -ErrorAction SilentlyContinue
$build = if ($regVer.CurrentBuildNumber) { [int]$regVer.CurrentBuildNumber } else { $osVer.Build }
$displayVer = if ($regVer.DisplayVersion) { $regVer.DisplayVersion } else { "" }
$productName = if ($build -ge 22000) { "Windows 11" } else { "Windows 10" }
if ($displayVer) { $productName = "$productName $displayVer (Build $build)" } else { $productName = "$productName (Build $build)" }

# Running YASB check
$yasbProc = Get-Process -Name "yasb" -ErrorAction SilentlyContinue | Select-Object -First 1
$yasbcPath = Find-Tool "yasbc"
if (-not $yasbcPath -and (Test-Path "C:\Program Files\YASB\yasbc.exe")) {
    $yasbcPath = "C:\Program Files\YASB\yasbc.exe"
}
$yasbInfo = [ordered]@{
    running       = ($null -ne $yasbProc)
    pid           = if ($yasbProc) { $yasbProc.Id } else { 0 }
    memoryMb      = if ($yasbProc) { [math]::Round($yasbProc.WorkingSet64 / 1MB, 1) } else { 0 }
    uptimeMinutes = if ($yasbProc -and $yasbProc.StartTime) { [math]::Round(((Get-Date) - $yasbProc.StartTime).TotalMinutes, 1) } else { 0 }
    yasbcPath     = $yasbcPath
    version       = if ($yasbcPath) { Get-ToolVersion $yasbcPath @("--version") } else { "" }
}

# Fonts check
$fontNames = @()
foreach ($key in @(
    "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts",
    "HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts"
)) {
    if (Test-Path $key) {
        $props = (Get-Item $key).Property
        if ($props) { $fontNames += $props }
    }
}
$hasJetBrains = ($fontNames | Where-Object { $_ -match "JetBrains\s*Mono" }).Count -gt 0
$hasCascadia = ($fontNames | Where-Object { $_ -match "Cascadia\s*Mono" }).Count -gt 0
$hasFluent = ($fontNames | Where-Object { $_ -match "Segoe Fluent Icons" }).Count -gt 0

# Dependency checks
$matugenPath = Find-Tool "matugen"
$uvPath = Find-Tool "uv"
$uvxPath = Find-Tool "uvx"
$pipxPath = Find-Tool "pipx"
$pythonPath = Find-Tool "python"
$gitPath = Find-Tool "git"
$pwshPath = Find-Tool "pwsh"
$winPsPath = Find-Tool "powershell"

# Detect Yasbrutalist Manager GUI (Inno Setup install, common folders, running portable copy, or beside CLI)
$ybCliPath = Find-Tool "yasbrutalist"
$managerExePath = ""
$managerVersion = ""
$managerKind = ""
foreach ($uninstKey in @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{92BF9568-A32A-4577-8AAB-00C9287C5AF6}_is1",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{92BF9568-A32A-4577-8AAB-00C9287C5AF6}_is1",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\{92BF9568-A32A-4577-8AAB-00C9287C5AF6}_is1"
)) {
    if (Test-Path $uninstKey) {
        $regApp = Get-ItemProperty $uninstKey -ErrorAction SilentlyContinue
        if ($regApp.InstallLocation) {
            $cand = Join-Path $regApp.InstallLocation "Yasbrutalist Manager.exe"
            if (Test-Path $cand) {
                $managerExePath = $cand
                $managerVersion = [string]$regApp.DisplayVersion
                $managerKind = "Setup"
                break
            }
        }
    }
}
if (-not $managerExePath) {
    $guiCandidates = @()
    if ($env:LOCALAPPDATA) {
        $guiCandidates += (Join-Path $env:LOCALAPPDATA "Programs\Yasbrutalist\Yasbrutalist Manager.exe")
        $guiCandidates += (Join-Path $env:LOCALAPPDATA "Yasbrutalist\Yasbrutalist Manager.exe")
    }
    if ($env:ProgramFiles) {
        $guiCandidates += (Join-Path $env:ProgramFiles "Yasbrutalist\Yasbrutalist Manager.exe")
    }
    if ($ybCliPath) {
        $guiCandidates += (Join-Path (Split-Path -Parent $ybCliPath) "Yasbrutalist Manager.exe")
    }
    foreach ($cand in $guiCandidates) {
        if ($cand -and (Test-Path $cand)) {
            $managerExePath = $cand
            $managerKind = if (Test-Path (Join-Path (Split-Path -Parent $cand) "installed.flag")) { "Setup" } else { "Portable" }
            break
        }
    }
}
if (-not $managerExePath) {
    $mgrProc = Get-Process -Name "Yasbrutalist Manager" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($mgrProc) {
        try {
            if ($mgrProc.MainModule -and $mgrProc.MainModule.FileName -and (Test-Path $mgrProc.MainModule.FileName)) {
                $managerExePath = $mgrProc.MainModule.FileName
                $managerKind = if (Test-Path (Join-Path (Split-Path -Parent $managerExePath) "installed.flag")) { "Setup" } else { "Portable" }
            }
        } catch {}
    }
}
if ($managerExePath -and -not $managerVersion) {
    $mgrDir = Split-Path -Parent $managerExePath
    foreach ($mf in @((Join-Path $mgrDir "installed.flag"), (Join-Path $mgrDir "_internal\yasbrutalist\shell\manifest.json"))) {
        if (Test-Path $mf) {
            try {
                $mj = Get-Content -Path $mf -Raw | ConvertFrom-Json
                if ($mj.shellVersion) { $managerVersion = [string]$mj.shellVersion; break }
            } catch {}
        }
    }
}
$ybCliSource = if ($ybCliPath) { "on PATH" } else { "" }
if (-not $ybCliPath -and $managerExePath) {
    $bundledCli = Join-Path (Split-Path -Parent $managerExePath) "yasbrutalist.exe"
    if (Test-Path $bundledCli) {
        $ybCliPath = $bundledCli
        $ybCliSource = "bundled with Manager"
    }
}
$ybCliVersion = if ($ybCliPath) { Get-ToolVersion $ybCliPath @("--version") } else { "" }

$deps = @()
$deps += [ordered]@{
    id         = "yasb"
    name       = "YASB 3 & yasbc CLI"
    category   = "Required"
    status     = if ($yasbcPath) { "ok" } else { "missing" }
    detail     = if ($yasbcPath) {
        $state = if ($yasbInfo.running) { "Running (PID $($yasbInfo.pid), $($yasbInfo.memoryMb) MB)" } else { "Installed (not running)" }
        if ($yasbInfo.version) { "$($yasbInfo.version) · $state" } else { $state }
    } else { "YASB 3 CLI not found on PATH." }
    path       = $yasbcPath
    installCmd = "winget install AmN.yasb"
}
$deps += [ordered]@{
    id         = "managerGui"
    name       = "Yasbrutalist Manager (Desktop GUI)"
    category   = "Optional"
    status     = if ($managerExePath) { "ok" } else { "missing" }
    detail     = if ($managerExePath) {
        $verPart = if ($managerVersion) { "v$managerVersion" } else { "Installed" }
        $kindPart = if ($managerKind) { " · $managerKind" } else { "" }
        "$verPart$kindPart"
    } else { "Not detected · Optional Windows desktop app for updates, backups & diagnostics" }
    path       = $managerExePath
    installCmd = "uvx --from git+https://github.com/Dadangdut33/yasbrutalist.git yasbrutalist-manager"
}
$deps += [ordered]@{
    id         = "yasbrutalistCli"
    name       = "Yasbrutalist CLI (yasbrutalist)"
    category   = "Optional"
    status     = if ($ybCliPath) { "ok" } else { "missing" }
    detail     = if ($ybCliPath) {
        $v = if ($ybCliVersion) { $ybCliVersion } else { "Installed" }
        if ($ybCliSource) { "$v · $ybCliSource" } else { $v }
    } else { "Not installed · Optional CLI for terminal updates, backups & diagnostics" }
    path       = $ybCliPath
    installCmd = "uv tool install git+https://github.com/Dadangdut33/yasbrutalist.git"
}
$deps += [ordered]@{
    id         = "dwm"
    name       = "Windows Backdrop (Mica / Acrylic)"
    category   = "Recommended"
    status     = if ($build -ge 22621) { "ok" } elseif ($build -ge 22000) { "warn" } else { "missing" }
    detail     = if ($build -ge 22621) { "$productName · Blur, Acrylic, Mica & Mica Alt supported" }
                 elseif ($build -ge 22000) { "$productName · Upgrade to 22H2+ for full Mica Alt & Acrylic" }
                 else { "$productName · Windows 11 22H2+ needed for system backdrop materials" }
    path       = ""
    installCmd = ""
}
$deps += [ordered]@{
    id         = "fonts"
    name       = "Fonts (JetBrains Mono & Fluent Icons)"
    category   = "Recommended"
    status     = if ($hasFluent -and ($hasJetBrains -or $hasCascadia)) { "ok" } elseif ($hasFluent) { "warn" } else { "missing" }
    detail     = ("Segoe Fluent Icons: {0} · JetBrains Mono: {1} · Cascadia Mono: {2}" -f `
        $(if ($hasFluent) { "Yes" } else { "Missing" }), `
        $(if ($hasJetBrains) { "Yes" } else { "No (fallback)" }), `
        $(if ($hasCascadia) { "Yes" } else { "No" }))
    path       = ""
    installCmd = "winget install DEVCOM.JetBrainsMonoNerdFont"
}
$deps += [ordered]@{
    id         = "matugen"
    name       = "Matugen (Wallpaper color generator)"
    category   = "Optional"
    status     = if ($matugenPath) { "ok" } else { "missing" }
    detail     = if ($matugenPath) {
        $ver = Get-ToolVersion $matugenPath @("--version")
        if ($ver) { $ver } else { "Installed" }
    } else { "Not installed · Needed only for dynamic wallpaper color palettes" }
    path       = $matugenPath
    installCmd = "cargo install matugen"
}
$deps += [ordered]@{
    id         = "uvx"
    name       = "uv / uvx (One-command CLI updater)"
    category   = "Recommended"
    status     = if ($uvxPath -or $uvPath) { "ok" } else { "missing" }
    detail     = if ($uvxPath) {
        $ver = Get-ToolVersion $uvPath @("--version")
        if ($ver) { $ver } else { "Installed" }
    } else { "Not installed · Recommended for one-command updates and rollbacks" }
    path       = if ($uvxPath) { $uvxPath } else { $uvPath }
    installCmd = "winget install astral-sh.uv"
}
$deps += [ordered]@{
    id         = "pipx"
    name       = "pipx (Global Python CLI installer)"
    category   = "Optional"
    status     = if ($pipxPath) { "ok" } else { "missing" }
    detail     = if ($pipxPath) {
        $ver = Get-ToolVersion $pipxPath @("--version")
        if ($ver) { "pipx $ver" } else { "Installed" }
    } else { "Not installed · Optional alternative to uvx" }
    path       = $pipxPath
    installCmd = "pip install --user pipx"
}
$deps += [ordered]@{
    id         = "python"
    name       = "Python 3"
    category   = "Optional"
    status     = if ($pythonPath) { "ok" } else { "missing" }
    detail     = if ($pythonPath) { Get-ToolVersion $pythonPath @("--version") } else { "Not installed · Needed for pipx or local checkout scripts" }
    path       = $pythonPath
    installCmd = "winget install Python.Python.3.12"
}
$deps += [ordered]@{
    id         = "git"
    name       = "Git"
    category   = "Optional"
    status     = if ($gitPath) { "ok" } else { "missing" }
    detail     = if ($gitPath) { Get-ToolVersion $gitPath @("--version") } else { "Not installed · Needed for installing directly from GitHub via uvx/pipx" }
    path       = $gitPath
    installCmd = "winget install Git.Git"
}
$deps += [ordered]@{
    id         = "powershell"
    name       = "PowerShell (Backdrop, Processes & Updater)"
    category   = "Required"
    status     = if ($winPsPath -or $pwshPath) { "ok" } else { "missing" }
    detail     = "Windows PowerShell $($PSVersionTable.PSVersion)" + $(if ($pwshPath) { " · PowerShell 7 also available" } else { "" })
    path       = if ($winPsPath) { $winPsPath } else { $pwshPath }
    installCmd = ""
}

# Storage locations
$configPath = Join-Path $InstallDir "config.yaml"
$configBakPath = Join-Path $InstallDir "config.yaml.bak"
$metaPath = Join-Path $InstallDir ".yasbrutalist-install.json"
$logPath = Join-Path $InstallDir "yasb.log"

$backupCount = 0
$backupBytes = 0
if (Test-Path $BackupRoot) {
    $bDirs = @(Get-ChildItem -Path $BackupRoot -Directory -ErrorAction SilentlyContinue)
    $backupCount = $bDirs.Count
    $bFiles = @(Get-ChildItem -Path $BackupRoot -File -Recurse -ErrorAction SilentlyContinue)
    foreach ($f in $bFiles) { $backupBytes += $f.Length }
}

$metaSummary = "Not recorded yet"
if (Test-Path $metaPath) {
    try {
        $m = Get-Content -Path $metaPath -Raw | ConvertFrom-Json
        $metaSummary = "$($m.source) · v$($m.version) · $($m.installedAt)"
    } catch {}
}

# Auto-detect widget DataFolder parent if DataRoot was provided or under LocalAppData/YASB
$resolvedDataRoot = ""
if ($DataRoot) {
    $clean = $DataRoot -replace "^file:///", ""
    $clean = [System.Uri]::UnescapeDataString($clean) -replace "/", "\"
    if (Test-Path $clean) {
        $resolvedDataRoot = if ((Get-Item $clean).PSIsContainer) { Split-Path -Parent $clean } else { Split-Path -Parent (Split-Path -Parent $clean) }
    } else {
        $resolvedDataRoot = Split-Path -Parent $clean
    }
}
if (-not $resolvedDataRoot) {
    foreach ($cand in @(
        (Join-Path $InstallDir "data"),
        (Join-Path $env:LOCALAPPDATA "yasb\data"),
        (Join-Path $env:APPDATA "yasb\data")
    )) {
        if (Test-Path $cand) { $resolvedDataRoot = $cand; break }
    }
}

$dataFilesSummary = "Created on first widget save"
$dataFilesList = ""
if ($resolvedDataRoot -and (Test-Path $resolvedDataRoot)) {
    $jsonFiles = @(Get-ChildItem -Path $resolvedDataRoot -Filter "*.json" -Recurse -ErrorAction SilentlyContinue)
    if ($jsonFiles.Count -gt 0) {
        $dataBytes = 0
        foreach ($jf in $jsonFiles) { $dataBytes += $jf.Length }
        $dataFilesSummary = "$($jsonFiles.Count) files · $(Format-Bytes $dataBytes)"
        $shownNames = @($jsonFiles | Select-Object -First 6 -ExpandProperty Name)
        $extra = $jsonFiles.Count - $shownNames.Count
        $dataFilesList = ($shownNames -join ", ") + $(if ($extra -gt 0) { " (+$extra more)" } else { "" })
    }
}

$storage = @(
    [ordered]@{
        id     = "config"
        label  = "Shell configuration (bars, widgets, hotzones, hotkeys)"
        path   = $configPath
        exists = (Test-Path $configPath)
        kind   = "file"
        info   = if (Test-Path $configPath) { Format-Bytes (Get-Item $configPath).Length } else { "Missing" }
    },
    [ordered]@{
        id     = "configBak"
        label  = "Last config.yaml safety backup"
        path   = $configBakPath
        exists = (Test-Path $configBakPath)
        kind   = "file"
        info   = if (Test-Path $configBakPath) { Format-Bytes (Get-Item $configBakPath).Length } else { "None yet" }
    },
    [ordered]@{
        id     = "installDir"
        label  = "Installed shell directory"
        path   = $InstallDir
        exists = (Test-Path $InstallDir)
        kind   = "dir"
        info   = $metaSummary
    },
    [ordered]@{
        id       = "dataDir"
        label    = "Widget & theme data (Matugen, Notes, Tasks, Clipboard, Pomodoro)"
        subtitle = $dataFilesList
        path     = if ($resolvedDataRoot) { $resolvedDataRoot } else { Join-Path $InstallDir "data" }
        exists   = ($resolvedDataRoot -ne "" -and (Test-Path $resolvedDataRoot))
        kind     = "dir"
        info     = $dataFilesSummary
    },
    [ordered]@{
        id     = "backupsDir"
        label  = "Shell update & replace backups"
        path   = $BackupRoot
        exists = (Test-Path $BackupRoot)
        kind   = "dir"
        info   = "$backupCount backup(s) · $(Format-Bytes $backupBytes)"
    },
    [ordered]@{
        id     = "logFile"
        label  = "YASB runtime log (errors, reloads, crashes)"
        path   = $logPath
        exists = (Test-Path $logPath)
        kind   = "file"
        info   = if (Test-Path $logPath) { Format-Bytes (Get-Item $logPath).Length } else { "Not created yet" }
    }
)

# Log health summary
$logHealth = [ordered]@{
    exists         = $false
    totalLines     = 0
    errorCount     = 0
    crashCount     = 0
    bindingLoops   = 0
    timerWarnCount = 0
    lastError      = ""
}
if (Test-Path $logPath) {
    $logHealth.exists = $true
    $lines = @(Get-Content -Path $logPath -Tail 1500 -ErrorAction SilentlyContinue)
    $logHealth.totalLines = $lines.Count
    foreach ($ln in $lines) {
        if ($ln -match "registerTimer") { $logHealth.timerWarnCount++ }
        elseif ($ln -match "fatal exception|access violation") { $logHealth.crashCount++; $logHealth.lastError = $ln.Trim() }
        elseif ($ln -match "Binding loop") { $logHealth.bindingLoops++ }
        elseif ($ln -match "\[ERROR\]") { $logHealth.errorCount++; $logHealth.lastError = $ln.Trim() }
    }
}

# Hotkey live RegisterHotKey probe for enabled shortcuts in config.yaml
$hotkeyProbes = @()
if (Test-Path $configPath) {
    $firstLine = Get-Content -Path $configPath -First 1 -ErrorAction SilentlyContinue
    if ($firstLine -and $firstLine.StartsWith("# Yasbrutalist v1 ")) {
        try {
            $stateJson = $firstLine.Substring(18) | ConvertFrom-Json
            if ($stateJson.hotkeys -and $stateJson.hotkeys.enabled -and $stateJson.hotkeys.items) {
                Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class YbDiagHotkey {
    [DllImport("user32.dll", SetLastError=true)] public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);
    [DllImport("user32.dll", SetLastError=true)] public static extern bool UnregisterHotKey(IntPtr hWnd, int id);
}
"@ -ErrorAction SilentlyContinue
                $vkMap = @{
                    "space"=0x20; "tab"=0x09; "enter"=0x0D; "return"=0x0D; "esc"=0x1B; "escape"=0x1B;
                    "backspace"=0x08; "del"=0x2E; "delete"=0x2E; "up"=0x26; "down"=0x28; "left"=0x25; "right"=0x27;
                    "home"=0x24; "end"=0x23; "pageup"=0x21; "pagedown"=0x22; "insert"=0x2D
                }
                for ($c = 65; $c -le 90; $c++) { $vkMap[([char]$c).ToString().ToLower()] = $c }
                for ($d = 48; $d -le 57; $d++) { $vkMap[([char]$d).ToString()] = $d }
                for ($f = 1; $f -le 24; $f++) { $vkMap["f$f"] = 0x6F + $f }

                $probeId = 7100
                foreach ($prop in $stateJson.hotkeys.items.PSObject.Properties) {
                    $entry = $prop.Value
                    if (-not $entry.enabled -or -not $entry.keys) { continue }
                    $parts = @(([string]$entry.keys).ToLower() -split "\+" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
                    $mod = [uint32]0x4000 # MOD_NOREPEAT
                    $vk = [uint32]0
                    foreach ($p in $parts) {
                        if ($p -eq "alt") { $mod = $mod -bor 1 }
                        elseif ($p -eq "ctrl" -or $p -eq "control") { $mod = $mod -bor 2 }
                        elseif ($p -eq "shift") { $mod = $mod -bor 4 }
                        elseif ($p -eq "win" -or $p -eq "meta" -or $p -eq "super" -or $p -eq "windows") { $mod = $mod -bor 8 }
                        elseif ($vkMap.ContainsKey($p)) { $vk = [uint32]$vkMap[$p] }
                    }
                    $status = "invalid"
                    $note = "Could not parse shortcut"
                    if ($vk -ne 0 -and ($mod -band 0x0F) -ne 0) {
                        $probeId++
                        $ok = [YbDiagHotkey]::RegisterHotKey([IntPtr]::Zero, $probeId, $mod, $vk)
                        $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
                        if ($ok) {
                            [void][YbDiagHotkey]::UnregisterHotKey([IntPtr]::Zero, $probeId)
                            if ($yasbInfo.running) {
                                $status = "warn"
                                $note = "Free in Windows — YASB has not claimed it (try Reload YASB or avoid Win+)"
                            } else {
                                $status = "ok"
                                $note = "Available in Windows (start YASB to bind)"
                            }
                        } elseif ($err -eq 1409) {
                            if ($yasbInfo.running) {
                                $status = "ok"
                                $note = "Claimed by YASB (or another app)"
                            } else {
                                $status = "missing"
                                $note = "Reserved by Windows or another running app (Error 1409)"
                            }
                        } else {
                            $status = "warn"
                            $note = "Windows error $err"
                        }
                    }
                    $hotkeyProbes += [ordered]@{
                        action = $prop.Name
                        keys   = [string]$entry.keys
                        status = $status
                        note   = $note
                    }
                }
            }
        } catch {}
    }
}

$out = [ordered]@{
    ok           = $true
    os           = $productName
    build        = $build
    yasb         = $yasbInfo
    dependencies = $deps
    storage      = $storage
    logHealth    = $logHealth
    hotkeyProbes = $hotkeyProbes
    checkedAt    = (Get-Date).ToString("HH:mm:ss")
}
$out | ConvertTo-Json -Depth 6 -Compress
