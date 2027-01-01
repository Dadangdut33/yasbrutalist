param(
    [ValidateSet('inspect', 'check', 'update', 'backup', 'restore', 'rollback', 'readSettings', 'migrate', 'reload')][string]$Action = 'inspect',
    [ValidateSet('release', 'nightly', 'main')][string]$Channel = 'release',
    [string]$Repo = 'Dadangdut33/yasbrutalist',
    [string]$Revision = '',
    [string]$TargetDir = '',
    [switch]$IncludeConfig,
    [string]$StarterBase64 = '',
    [switch]$SkipInventory
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Resolve-TargetDir {
    if ($TargetDir) { return [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $TargetDir -ErrorAction Stop).Path).TrimEnd('\', '/') }
    try {
        $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
        if ($yasbc) {
            $out = (& $yasbc.Source -c 2>$null | Out-String).Trim()
            if ($out -and (Test-Path -LiteralPath $out)) { return [IO.Path]::GetFullPath($out).TrimEnd('\', '/') }
        }
    } catch {}
    $here = Resolve-Path (Join-Path $PSScriptRoot '..\..\..')
    return [IO.Path]::GetFullPath($here.Path).TrimEnd('\', '/')
}

function Get-BackupRoot([string]$DestRoot) {
    if ($DestRoot) {
        $parent = Split-Path -Parent $DestRoot
        if ($parent) { return (Join-Path $parent 'yasb-backups') }
    }
    return (Join-Path $env:USERPROFILE '.config\yasb-backups')
}

. (Join-Path $PSScriptRoot 'backup_store.ps1')

function Copy-ShellPayload {
    param([string]$SourceRoot, [string]$DestRoot, [string]$BackupTag)
    $SourceRoot = Get-CanonicalPath $SourceRoot
    $DestRoot = Get-CanonicalPath $DestRoot
    $entries = @('shell', 'widgets', 'layouts', 'themes', 'manifest.json', 'changelog.json', '.github/FUNDING.yml')
    $backupDir = Join-Path (Get-BackupRoot $DestRoot) ((Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $BackupTag)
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
                    $bDst = Join-Path $backupDir $rel
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bDst) | Out-Null
                    Copy-Item -LiteralPath $dst -Destination $bDst -Force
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
                    $bDst = Join-Path $backupDir $entry
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bDst) | Out-Null
                    Copy-Item -LiteralPath $dst -Destination $bDst -Force
                    $backedUp++
                }
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
                Copy-Item -LiteralPath $src -Destination $dst -Force
                $copied++
            }
        }
    }
    foreach ($legacyMod in @('BrutShell', 'BrutKit', 'BrutSkin', 'BrutMenu')) {
        $legacyDir = Join-Path $DestRoot "widgets\$legacyMod"
        if (Test-Path -LiteralPath $legacyDir -PathType Container) {
            $legacyDst = Join-Path $backupDir "widgets\$legacyMod"
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $legacyDst) | Out-Null
            Copy-Item -LiteralPath $legacyDir -Destination $legacyDst -Recurse -Force
            Remove-Item -LiteralPath $legacyDir -Recurse -Force
            $backedUp++
        }
    }
    $bsLive = Join-Path $DestRoot 'shell\BrutShell'
    if (Test-Path -LiteralPath $bsLive -PathType Container) {
        $keepRoot = @('qmldir', 'Shell.qml', 'ShellData.qml', 'Model.js', 'ProcessData.js', 'Release.js', 'Activity.js', 'NetworkLog.js')
        foreach ($staleFile in @(Get-ChildItem -LiteralPath $bsLive -File -Force)) {
            if ($keepRoot -contains $staleFile.Name) { continue }
            $staleDst = Join-Path $backupDir "shell\BrutShell\$($staleFile.Name)"
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $staleDst) | Out-Null
            Copy-Item -LiteralPath $staleFile.FullName -Destination $staleDst -Force
            Remove-Item -LiteralPath $staleFile.FullName -Force
            $backedUp++
        }
        $legacySettings = Join-Path $bsLive 'settings'
        if (Test-Path -LiteralPath $legacySettings -PathType Container) {
            $staleDst = Join-Path $backupDir 'shell\BrutShell\settings'
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $staleDst) | Out-Null
            Copy-Item -LiteralPath $legacySettings -Destination $staleDst -Recurse -Force
            Remove-Item -LiteralPath $legacySettings -Recurse -Force
            $backedUp++
        }
    }
    return @{ copied = $copied; backedUp = $backedUp; backupDir = if ($backedUp -gt 0) { $backupDir } else { '' } }
}

$dest = Resolve-TargetDir
$backupRootPath = Get-BackupRoot $dest
$manifestPath = Join-Path $dest 'manifest.json'
$metaPath = Join-Path $dest '.yasbrutalist-install.json'
$manifest = $null
if (Test-Path -LiteralPath $manifestPath) {
    try { $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json } catch {}
}
$meta = $null
if (Test-Path -LiteralPath $metaPath) {
    try { $meta = Get-Content -LiteralPath $metaPath -Raw | ConvertFrom-Json } catch {}
}

$shellVersion = if ($manifest -and $manifest.shellVersion) { [string]$manifest.shellVersion } else { 'unknown' }
$pkgVersion = if ($manifest -and $null -ne $manifest.version) { [int]$manifest.version } else { 0 }

if ($Action -eq 'inspect') {
    $source = 'Manual / Local'
    if ($manifest.source) { $source = 'yasbc addons' }
    $installedAt = ''
    $commit = ''
    if ($meta -and $meta.source) {
        $source = [string]$meta.source
        if ($meta.installedAt) { $installedAt = [string]$meta.installedAt }
        if ($meta.commit) { $commit = [string]$meta.commit }
    } elseif (Test-Path -LiteralPath (Join-Path $dest '.git')) {
        $source = 'Git checkout'
    }
    $starter = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($StarterBase64))
    $allBackups = @(if (!$SkipInventory) { Get-BackupInventory $dest $starter })
    $available = @($allBackups | Where-Object { !$_.issue -and $_.fileCount -gt 0 })
    $publicBackups = @($allBackups | ForEach-Object {
        [ordered]@{
            name      = $_.name
            kind      = $_.kind
            shell     = $_.shell
            date      = $_.date
            fileCount = $_.fileCount
            hasConfig = $_.hasConfig
            isZip     = $_.isZip
            hasSettings = $_.hasSettings
            starter = $_.starter
            barCount = $_.barCount
            hasShell = $_.hasShell
            issue = $_.issue
        }
    })
    ConvertTo-Json -Compress -Depth 6 -InputObject ([ordered]@{
        ok             = $true
        shellVersion   = $shellVersion
        packageVersion = $pkgVersion
        installDir     = $dest
        backupDir      = $backupRootPath
        source         = $source
        installedAt    = $installedAt
        commit         = $commit
        channel        = [string]$meta.channel
        backupCount    = $allBackups.Count
        latestBackup   = if ($available.Count) { $available[0].name } else { '' }
        backups        = @($publicBackups)
        nativeInstall   = [bool]$manifest.source
        hasYasbc       = [bool](Get-Command yasbc -ErrorAction SilentlyContinue)
    })
    exit 0
}

if ($Action -eq 'backup') {
    try {
        $res = New-FullBackup -DestRoot $dest -Tag 'manual'
        ConvertTo-Json -Compress -InputObject @{
            ok         = $true
            backupName = $res.name
            backupDir  = $res.path
            fileCount  = $res.fileCount
            message    = "Saved backup $($res.name) ($($res.fileCount) files) to $backupRootPath."
        }
    } catch {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = "Backup failed: $($_.Exception.Message)" }
    }
    exit 0
}

if ($Action -eq 'reload') {
    $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
    if (-not $yasbc) {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = 'yasbc was not found on PATH.' }
        exit 0
    }
    & $yasbc.Source reload 2>&1 | Out-Null
    ConvertTo-Json -Compress -InputObject @{ ok = ($LASTEXITCODE -eq 0); message = 'Reload requested.' }
    exit 0
}

if ($Action -eq 'check') {
    $headers = @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0'; 'Accept' = 'application/vnd.github+json' }
    try {
        if ($Channel -eq 'release') {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 12
            if (!$rel.tag_name) { throw 'No stable version was returned.' }
            # The release body includes installation instructions after the notes.
            $notes = (([string]$rel.body -split '(?m)^(?:\*\*Full Changelog\*\*|## Install |## Downloads)', 2)[0]).Trim()
            $result = @{ ok = $true; revision = [string]$rel.tag_name; notes = $notes }
        } else {
            $head = @(Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits?sha=nightly&per_page=1" -Headers $headers -TimeoutSec 12)[0]
            $sha = [string]($head.sha | Select-Object -First 1)
            if ($sha -notmatch '^[a-f0-9]{40}$') { throw 'No nightly build was returned.' }
            $result = @{ ok = $true; revision = $sha }
        }
    } catch {
        $message = if ($Channel -eq 'release' -and $_.Exception.Response.StatusCode -eq 404) {
            'No stable release is available from this repository. You can check Nightly separately.'
        } else { 'Could not check GitHub. Try again later.' }
        $result = @{ ok = $false; error = $message }
    }
    ConvertTo-Json -Compress -InputObject $result
    exit 0
}

if ($Action -in @('rollback','restore','readSettings')) {
    try {
        $entry = Get-BackupInventory $dest | Where-Object { (!$Revision -and !$_.issue) -or $_.name -eq $Revision } | Select-Object -First 1
        if (!$entry) { throw 'Backup not found. Refresh and try again.' }
        if ($entry.issue) { throw $entry.issue }
        if ($Action -eq 'readSettings') {
            $raw = Read-BackupSettings $entry
            if (!$raw.StartsWith('# Yasbrutalist v1 ')) { throw 'This backup has no Yasbrutalist settings.' }
            $result = @{ok=$true; configText=$raw; backupName=$entry.name}
        } else {
            $result = Restore-Snapshot $entry $dest -WithConfig:$IncludeConfig
        }
        ConvertTo-Json -Compress -InputObject $result
    } catch {
        ConvertTo-Json -Compress -InputObject @{ok=$false; error="Restore failed. $($_.Exception.Message)"}
    }
    exit 0
}

# Run outside the active config. The native addon installer can stop this QML host
# and replace every script in it, including the updater itself.
if ($Action -eq 'migrate' -or ($Action -eq 'update' -and $Channel -eq 'release' -and !$TargetDir -and $manifest.source)) {
    try {
        $cli = Get-Command yasbc.exe -CommandType Application -ErrorAction Stop
        if ($TargetDir -or $manifest.id -ne 'dadangdut33.yasbrutalist' -or
            (& $cli.Source -c | Out-String).Trim() -ne $dest) { throw 'Select the active Yasbrutalist installation.' }
        if ($Action -eq 'migrate' -and $manifest.source) { throw 'This installation already uses yasbc.' }
        if ($Repo -ne "Dadangdut33/yasbrutalist") { throw "Unknown addon repository." }
        if ($manifest.source -and $manifest.source.TrimEnd('/') -ne "https://github.com/$Repo") {
            throw 'The installed addon source does not match this repository.'
        }
        $snapshot = New-FullBackup $dest "pre-$Action"
        if ($Action -eq 'update') {
            $request = @{
                revision = $Revision
                starter = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($StarterBase64))
            }
            [IO.File]::WriteAllText((Join-Path $snapshot.path 'update-request.json'), ($request | ConvertTo-Json -Compress))
        }
        $worker = Join-Path $snapshot.path 'addon_transfer.ps1'
        [IO.File]::Copy((Join-Path $PSScriptRoot 'addon_transfer.ps1'), $worker)
        [IO.File]::Copy((Join-Path $PSScriptRoot 'snapshot_io.ps1'), (Join-Path $snapshot.path 'snapshot_io.ps1'))
        Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -WorkingDirectory $snapshot.path -ArgumentList @(
            '-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-File',('"' + $worker + '"'),
            '-Mode',$Action,'-LauncherPid',$PID)
        $result = @{ok=$true; pending=$true; message="Backup saved as $($snapshot.name). YASB will restart. Check Backups for the result."}
    } catch { $result = @{ok=$false; error=$_.Exception.Message} }
    ConvertTo-Json -Compress -InputObject $result
    exit 0
}

if ($Action -eq 'update') {
    $headers = @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0' }
    $downloadUrl = ''
    $sourceLabel = 'In-app updater'
    $commitRef = ''
    if ($Channel -eq 'release') {
        try {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 12
            if (!$Revision -or $rel.tag_name -ne $Revision) { throw 'Release changed.' }
            $zip = @($rel.assets | Where-Object { $_.name -eq 'yasbrutalist.zip' } | Select-Object -First 1)
            if ($zip.Count -gt 0) {
                $downloadUrl = [string]$zip[0].browser_download_url
                $sourceLabel = "In-app updater ($($rel.tag_name))"
            } elseif ($rel.zipball_url) {
                $downloadUrl = [string]$rel.zipball_url
                $sourceLabel = "In-app updater ($($rel.tag_name))"
            }
        } catch {}
    }
    if (-not $downloadUrl -and ($Channel -eq 'nightly' -or $Channel -eq 'main')) {
        if ($Revision -match '^[a-f0-9]{40}$') {
            $commitRef = $Revision
            $downloadUrl = "https://github.com/$Repo/archive/$commitRef.zip"
            $sourceLabel = "Nightly ($($commitRef.Substring(0,7)))"
        }
    }
    if (-not $downloadUrl) {
        ConvertTo-Json -Compress -InputObject @{
            ok    = $false
            error = 'The checked build is unavailable or changed. Check for updates again.'
        }
        exit 0
    }
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('yb-update-' + [guid]::NewGuid().ToString('N'))
    $zipFile = Join-Path $tmp 'package.zip'
    $extDir = Join-Path $tmp 'extract'
    try {
        New-Item -ItemType Directory -Force -Path $extDir | Out-Null
        Invoke-WebRequest -Uri $downloadUrl -Headers $headers -OutFile $zipFile -TimeoutSec 30 -UseBasicParsing
        # Expand-Archive from PowerShell 7 can load under Windows PowerShell 5.1
        # and call an overwrite overload absent from .NET Framework. This GUID
        # directory is empty, so use the two-argument API available on both.
        [IO.Compression.ZipFile]::ExtractToDirectory($zipFile, $extDir)
        $payloadRoot = $extDir
        if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'manifest.json'))) {
            $sub = @(Get-ChildItem -LiteralPath $extDir -Directory | Select-Object -First 1)
            if ($sub.Count -gt 0 -and (Test-Path -LiteralPath (Join-Path $sub[0].FullName 'manifest.json'))) {
                $payloadRoot = $sub[0].FullName
            }
        }
        foreach ($file in 'manifest.json', 'layouts\neobrutal.qml', 'themes\neobrutal.qml', 'shell\BrutShell\Shell.qml') {
            if (!(Test-Path -LiteralPath (Join-Path $payloadRoot $file) -PathType Leaf)) {
                throw "Downloaded shell is missing $file."
            }
        }
        $newManifest = Get-Content -LiteralPath (Join-Path $payloadRoot 'manifest.json') -Raw | ConvertFrom-Json
        if ($newManifest.id -ne 'dadangdut33.yasbrutalist' -or !$newManifest.shellVersion -or
            ($Channel -eq 'release' -and "v$($newManifest.shellVersion)" -ne $Revision)) {
            throw 'Downloaded archive does not match the requested shell and version.'
        }
        $res = Copy-ShellPayload -SourceRoot $payloadRoot -DestRoot $dest -BackupTag 'inapp'
        if ($res.backupDir -and (Test-Path -LiteralPath $metaPath)) {
            Copy-Item -LiteralPath $metaPath -Destination $res.backupDir
        }
        $newVer = if ($newManifest.shellVersion) { [string]$newManifest.shellVersion } else { $shellVersion }
        $metaObj = @{
            source      = $sourceLabel
            channel     = $Channel
            version     = $newVer
            installedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            repo        = $Repo
            commit      = $commitRef
        }
        Set-Content -LiteralPath $metaPath -Value (ConvertTo-Json -InputObject $metaObj -Depth 4) -Encoding UTF8
        $msg = if ($res.copied -eq 0) {
            "Already up to date (v$newVer). Your config.yaml is unchanged."
        } else {
            "Updated $($res.copied) file(s) to v$newVer. Your config.yaml was preserved. Click Reload YASB to load changes."
        }
        ConvertTo-Json -Compress -InputObject @{
            ok           = $true
            updatedFiles = $res.copied
            backedUp     = $res.backedUp
            backupDir    = $res.backupDir
            version      = $newVer
            source       = $sourceLabel
            message      = $msg
        }
    } catch {
        ConvertTo-Json -Compress -InputObject @{
            ok    = $false
            error = "Update failed: $($_.Exception.Message)"
        }
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    exit 0
}
