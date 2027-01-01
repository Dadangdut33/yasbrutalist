# Shared by explicit destination installs and the detached live ZIP worker.
# The worker already holds a verified full snapshot before it changes any files.
function Copy-ShellPayload {
    param([string]$SourceRoot, [string]$DestRoot, [string]$BackupTag, [switch]$FullBackup)
    $SourceRoot = Get-CanonicalPath $SourceRoot
    $DestRoot = Get-CanonicalPath $DestRoot
    $entries = @('shell', 'widgets', 'layouts', 'themes', 'manifest.json', 'changelog.json', '.github/FUNDING.yml')
    $backupDir = if (!$FullBackup) { Join-Path (Get-BackupRoot $DestRoot) ((Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $BackupTag) }
    $backedUp = 0
    $copied = 0
    foreach ($entry in $entries) {
        $src = Join-Path $SourceRoot $entry
        if (-not (Test-Path -LiteralPath $src)) { continue }
        if (Test-Path -LiteralPath $src -PathType Container) {
            Get-ChildItem -LiteralPath $src -Recurse -File | Sort-Object @{ Expression = {
                $r = $_.FullName.Substring($SourceRoot.Length).TrimStart('\', '/').Replace('\', '/').ToLowerInvariant()
                if ($r.StartsWith('shell/brutskin/')) { 0 }
                elseif ($r.StartsWith('shell/brutkit/')) { 1 }
                elseif ($r.StartsWith('shell/brutshell/') -or $r.StartsWith('shell/brutmenu/')) { 2 }
                elseif ($r.StartsWith('themes/')) { 3 }
                elseif ($r.StartsWith('widgets/')) { 4 }
                elseif ($r.StartsWith('layouts/')) { 5 }
                else { 6 }
            }}, FullName | ForEach-Object {
                $rel = $_.FullName.Substring($SourceRoot.Length).TrimStart('\', '/')
                $dst = Join-Path $DestRoot $rel
                if (Test-Path -LiteralPath $dst) {
                    $same = $false
                    try {
                        $same = (Get-SnapshotHash $_.FullName) -eq (Get-SnapshotHash $dst)
                    } catch {}
                    if ($same) { return }
                    if (!$FullBackup) {
                        $bDst = Join-Path $backupDir $rel
                        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bDst) | Out-Null
                        Copy-Item -LiteralPath $dst -Destination $bDst -Force
                    }
                    $backedUp++
                }
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
                Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
                $copied++
            }
        } else {
            $dst = Join-Path $DestRoot $entry
            $same = $false
            if (Test-Path -LiteralPath $dst) {
                try {
                    $same = (Get-SnapshotHash $src) -eq (Get-SnapshotHash $dst)
                } catch {}
            }
            if (-not $same) {
                if (Test-Path -LiteralPath $dst) {
                    if (!$FullBackup) {
                        $bDst = Join-Path $backupDir $entry
                        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bDst) | Out-Null
                        Copy-Item -LiteralPath $dst -Destination $bDst -Force
                    }
                    $backedUp++
                }
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
                Copy-Item -LiteralPath $src -Destination $dst -Force
                $copied++
            }
        }
    }
    foreach ($relative in (Get-RelocatedShellFiles $SourceRoot $DestRoot)) {
        Remove-RelocatedShellFile $DestRoot $relative $backupDir
        $backedUp++
        $copied++
    }
    foreach ($legacyMod in @('BrutShell', 'BrutKit', 'BrutSkin', 'BrutMenu')) {
        $legacyDir = Join-Path $DestRoot "widgets\$legacyMod"
        if (Test-Path -LiteralPath $legacyDir -PathType Container) {
            if (!$FullBackup) {
                $legacyDst = Join-Path $backupDir "widgets\$legacyMod"
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $legacyDst) | Out-Null
                Copy-Item -LiteralPath $legacyDir -Destination $legacyDst -Recurse -Force
            }
            Remove-Item -LiteralPath $legacyDir -Recurse -Force
            $backedUp++
        }
    }
    $bsLive = Join-Path $DestRoot 'shell\BrutShell'
    if (Test-Path -LiteralPath $bsLive -PathType Container) {
        $keepRoot = @('qmldir', 'Shell.qml', 'ShellData.qml', 'Model.js', 'ProcessData.js', 'Release.js', 'Activity.js', 'NetworkLog.js')
        foreach ($staleFile in @(Get-ChildItem -LiteralPath $bsLive -File -Force)) {
            if ($keepRoot -contains $staleFile.Name) { continue }
            if (!$FullBackup) {
                $staleDst = Join-Path $backupDir "shell\BrutShell\$($staleFile.Name)"
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $staleDst) | Out-Null
                Copy-Item -LiteralPath $staleFile.FullName -Destination $staleDst -Force
            }
            Remove-Item -LiteralPath $staleFile.FullName -Force
            $backedUp++
        }
        $legacySettings = Join-Path $bsLive 'settings'
        if (Test-Path -LiteralPath $legacySettings -PathType Container) {
            if (!$FullBackup) {
                $staleDst = Join-Path $backupDir 'shell\BrutShell\settings'
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $staleDst) | Out-Null
                Copy-Item -LiteralPath $legacySettings -Destination $staleDst -Recurse -Force
            }
            Remove-Item -LiteralPath $legacySettings -Recurse -Force
            $backedUp++
        }
    }
    return @{ copied = $copied; backedUp = $backedUp; backupDir = if ($backedUp -gt 0) { $backupDir } else { '' } }
}
