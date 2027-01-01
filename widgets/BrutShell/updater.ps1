param(
    [ValidateSet('inspect', 'check', 'update', 'backup', 'restore', 'rollback', 'reload')][string]$Action = 'inspect',
    [ValidateSet('release', 'main')][string]$Channel = 'release',
    [string]$Repo = 'Dadangdut33/yasbrutalist',
    [string]$Revision = '',
    [string]$TargetDir = '',
    [switch]$IncludeConfig
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Resolve-TargetDir {
    if ($TargetDir) { return (Resolve-Path -LiteralPath $TargetDir -ErrorAction Stop).Path }
    try {
        $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
        if ($yasbc) {
            $out = (& $yasbc.Source -c 2>$null | Out-String).Trim()
            if ($out -and (Test-Path -LiteralPath $out)) { return $out }
        }
    } catch {}
    $here = Resolve-Path (Join-Path $PSScriptRoot '..\..')
    return $here.Path
}

function Get-BackupRoot([string]$DestRoot) {
    if ($DestRoot) {
        $parent = Split-Path -Parent $DestRoot
        if ($parent) { return (Join-Path $parent 'yasb-backups') }
    }
    return (Join-Path $env:USERPROFILE '.config\yasb-backups')
}

function Get-BackupInventory([string]$DestRoot) {
    $root = Get-BackupRoot $DestRoot
    if (-not (Test-Path -LiteralPath $root)) { return @() }
    $items = @()
    $dirNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

    foreach ($d in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
        [void]$dirNames.Add($d.Name)
        $metaFile = Join-Path $d.FullName 'backup-meta.json'
        $kind = 'backup'
        $shellLabel = 'Yasbrutalist'
        $filesRoot = $d.FullName
        $fileCount = 0
        $hasConfig = $false

        if (Test-Path -LiteralPath $metaFile) {
            try {
                $m = Get-Content -LiteralPath $metaFile -Raw | ConvertFrom-Json
                if ($m.kind) { $kind = [string]$m.kind }
                if ($m.previousShell) { $shellLabel = [string]$m.previousShell }
                if (Test-Path -LiteralPath (Join-Path $d.FullName 'files')) { $filesRoot = Join-Path $d.FullName 'files' }
            } catch {}
        } elseif ($d.Name.StartsWith('backup_')) {
            $kind = 'yasb-addon'
            $shellLabel = 'YASB Addon Backup'
        } elseif ($d.Name.EndsWith('-inapp')) {
            $kind = 'inapp'
        } elseif ($d.Name.EndsWith('-manual')) {
            $kind = 'manual'
        } elseif ($d.Name.EndsWith('-sync')) {
            $kind = 'sync'
        }

        $allFiles = @(Get-ChildItem -LiteralPath $filesRoot -Recurse -File -ErrorAction SilentlyContinue)
        $fileCount = $allFiles.Count
        $hasConfig = Test-Path -LiteralPath (Join-Path $filesRoot 'config.yaml')
        $items += [ordered]@{
            name      = $d.Name
            path      = $d.FullName
            filesRoot = $filesRoot
            kind      = $kind
            shell     = $shellLabel
            date      = $d.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
            sortTicks = $d.LastWriteTimeUtc.Ticks
            fileCount = $fileCount
            hasConfig = $hasConfig
            isZip     = $false
        }
    }

    # Include standalone YASB backup ZIPs when no unpacked directory with the same stem exists
    foreach ($z in @(Get-ChildItem -LiteralPath $root -File -Filter '*.zip' -ErrorAction SilentlyContinue)) {
        $stem = [IO.Path]::GetFileNameWithoutExtension($z.Name)
        if ($dirNames.Contains($stem)) { continue }
        $items += [ordered]@{
            name      = $z.Name
            path      = $z.FullName
            filesRoot = ''
            kind      = if ($z.Name.StartsWith('backup_')) { 'yasb-addon' } else { 'zip' }
            shell     = if ($z.Name.StartsWith('backup_')) { 'YASB Addon ZIP' } else { 'ZIP Archive' }
            date      = $z.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
            sortTicks = $z.LastWriteTimeUtc.Ticks
            fileCount = 0
            hasConfig = $true
            isZip     = $true
        }
    }

    return @($items | Sort-Object -Property sortTicks, name -Descending)
}

function Copy-ShellPayload {
    param([string]$SourceRoot, [string]$DestRoot, [string]$BackupTag)
    $entries = @('widgets', 'layouts', 'themes', 'manifest.json', 'changelog.json', '.github/FUNDING.yml')
    $backupDir = Join-Path (Get-BackupRoot $DestRoot) ((Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $BackupTag)
    $backedUp = 0
    $copied = 0
    foreach ($entry in $entries) {
        $src = Join-Path $SourceRoot $entry
        if (-not (Test-Path -LiteralPath $src)) { continue }
        if (Test-Path -LiteralPath $src -PathType Container) {
            Get-ChildItem -LiteralPath $src -Recurse -File | Sort-Object @{ Expression = {
                $r = $_.FullName.Substring($SourceRoot.Length).TrimStart('\', '/').Replace('\', '/').ToLowerInvariant()
                if ($r.StartsWith('widgets/brutskin/')) { 0 }
                elseif ($r.StartsWith('widgets/brutkit/')) { 1 }
                elseif ($r.StartsWith('widgets/brutshell/')) { 2 }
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
                        $same = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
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
                    $same = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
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
    return @{ copied = $copied; backedUp = $backedUp; backupDir = if ($backedUp -gt 0) { $backupDir } else { '' } }
}

function New-FullBackup([string]$DestRoot, [string]$Tag) {
    $backupRoot = Get-BackupRoot $DestRoot
    $folderName = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $Tag
    $folder = Join-Path $backupRoot $folderName
    $filesDir = Join-Path $folder 'files'
    New-Item -ItemType Directory -Force -Path $filesDir | Out-Null
    $skipNames = @('yasb.log', '__pycache__', '.git', '.DS_Store', 'Thumbs.db')
    $copied = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $DestRoot -Recurse -File -ErrorAction SilentlyContinue)) {
        $rel = $f.FullName.Substring($DestRoot.Length).TrimStart('\', '/')
        $parts = $rel -split '[\\/]'
        $skip = $false
        foreach ($p in $parts) { if ($skipNames -contains $p) { $skip = $true; break } }
        if ($skip -or $rel.EndsWith('.log') -or $rel.EndsWith('.lock') -or $rel.EndsWith('.tmp')) { continue }
        $dst = Join-Path $filesDir $rel
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item -LiteralPath $f.FullName -Destination $dst -Force
        $copied += ($rel.Replace('\', '/'))
    }
    $metaObj = [ordered]@{
        kind          = $Tag
        timestamp     = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        target        = $DestRoot
        previousShell = 'Yasbrutalist'
        fileCount     = $copied.Count
        files         = $copied
    }
    Set-Content -LiteralPath (Join-Path $folder 'backup-meta.json') -Value (ConvertTo-Json -InputObject $metaObj -Depth 4) -Encoding UTF8
    return @{ name = $folderName; path = $folder; fileCount = $copied.Count }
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
    $installedAt = ''
    $commit = ''
    if ($meta -and $meta.source) {
        $source = [string]$meta.source
        if ($meta.installedAt) { $installedAt = [string]$meta.installedAt }
        if ($meta.commit) { $commit = [string]$meta.commit }
    } elseif (Test-Path -LiteralPath (Join-Path $dest '.git')) {
        $source = 'Git checkout'
    }
    $allBackups = @(Get-BackupInventory $dest)
    $inappBackups = @($allBackups | Where-Object { $_.kind -eq 'inapp' })
    $publicBackups = @($allBackups | Select-Object -First 20 | ForEach-Object {
        [ordered]@{
            name      = $_.name
            kind      = $_.kind
            shell     = $_.shell
            date      = $_.date
            fileCount = $_.fileCount
            hasConfig = $_.hasConfig
            isZip     = $_.isZip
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
        latestBackup   = if ($inappBackups.Count -gt 0) { $inappBackups[0].name } elseif ($allBackups.Count -gt 0) { $allBackups[0].name } else { '' }
        backups        = @($publicBackups)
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
            $result = @{ ok = $true; revision = [string]$rel.tag_name }
        } else {
            $head = @(Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits?per_page=1" -Headers $headers -TimeoutSec 12)[0]
            $sha = [string]($head.sha | Select-Object -First 1)
            if ($sha -notmatch '^[a-f0-9]{40}$') { throw 'No development build was returned.' }
            $result = @{ ok = $true; revision = $sha }
        }
    } catch {
        $message = if ($Channel -eq 'release' -and $_.Exception.Response.StatusCode -eq 404) {
            'No stable release is available from this repository. You can check Development separately.'
        } else { 'Could not check GitHub. Try again later.' }
        $result = @{ ok = $false; error = $message }
    }
    ConvertTo-Json -Compress -InputObject $result
    exit 0
}

if ($Action -eq 'rollback' -or $Action -eq 'restore') {
    $backups = @(Get-BackupInventory $dest)
    if ($backups.Count -eq 0) {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = "No backups found under $backupRootPath." }
        exit 0
    }
    $chosen = if ($Revision) {
        @($backups | Where-Object { $_.name -eq $Revision } | Select-Object -First 1)
    } else {
        @($backups | Select-Object -First 1)
    }
    if ($chosen.Count -eq 0) {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = "Backup '$Revision' was not found. Refresh and try again." }
        exit 0
    }
    $entry = $chosen[0]
    $tmpZip = ''
    try {
        $sourceRoot = $entry.filesRoot
        if ($entry.isZip) {
            $tmpZip = Join-Path ([System.IO.Path]::GetTempPath()) ('yb-restore-' + [guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Force -Path $tmpZip | Out-Null
            Expand-Archive -LiteralPath $entry.path -DestinationPath $tmpZip -Force
            $sourceRoot = $tmpZip
        }
        $safety = New-FullBackup -DestRoot $dest -Tag 'pre-restore'
        $restored = 0
        $skipMeta = @('backup-meta.json', 'yasb.log')
        Get-ChildItem -LiteralPath $sourceRoot -Recurse -File | ForEach-Object {
            $rel = $_.FullName.Substring($sourceRoot.Length).TrimStart('\', '/')
            if ($skipMeta -contains $rel) { return }
            if (-not $IncludeConfig -and $rel -eq 'config.yaml') { return }
            $dst = Join-Path $dest $rel
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
            Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
            $restored++
        }
        $cfgNote = if ($IncludeConfig) { ' (including config.yaml)' } else { ' (config.yaml preserved)' }
        ConvertTo-Json -Compress -InputObject @{
            ok            = $true
            restoredFiles = $restored
            backupName    = $entry.name
            safetyBackup  = $safety.name
            message       = "Restored $restored file(s) from $($entry.name)$cfgNote. Safety backup: $($safety.name). Reload YASB to apply."
        }
    } catch {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = "Restore failed: $($_.Exception.Message)" }
    } finally {
        if ($tmpZip -and (Test-Path -LiteralPath $tmpZip)) {
            Remove-Item -LiteralPath $tmpZip -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    exit 0
}

if ($Action -eq 'update') {
    $headers = @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0' }
    # Prioritize YASB 3's native `yasbc addons` on stable release updates when targeting live config
    $yasbcCmd = Get-Command yasbc -ErrorAction SilentlyContinue
    if ($Channel -eq 'release' -and -not $TargetDir -and $yasbcCmd) {
        $cfgPath = Join-Path $dest 'config.yaml'
        $savedCfg = if (Test-Path -LiteralPath $cfgPath) { [IO.File]::ReadAllBytes($cfgPath) } else { $null }
        try {
            $out = & $yasbcCmd.Source addons update dadangdut33.yasbrutalist 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0) {
                $out = & $yasbcCmd.Source addons install "https://github.com/$Repo" --force 2>&1 | Out-String
            }
            if ($LASTEXITCODE -eq 0) {
                if ($null -ne $savedCfg) {
                    [IO.File]::WriteAllBytes($cfgPath, $savedCfg)
                }
                $newManifest = if (Test-Path -LiteralPath $manifestPath) { Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json } else { $null }
                $newVer = if ($newManifest -and $newManifest.shellVersion) { [string]$newManifest.shellVersion } else { $Revision.TrimStart('v') }
                $metaObj = @{
                    source      = "yasbc addons ($Revision)"
                    channel     = $Channel
                    version     = $newVer
                    installedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
                    repo        = $Repo
                    commit      = ''
                }
                Set-Content -LiteralPath $metaPath -Value (ConvertTo-Json -InputObject $metaObj -Depth 4) -Encoding UTF8
                ConvertTo-Json -Compress -InputObject @{
                    ok           = $true
                    updatedFiles = 1
                    backedUp     = 1
                    backupDir    = $backupRootPath
                    version      = $newVer
                    source       = "yasbc addons"
                    message      = "Updated via yasbc addons to v$newVer. Your config.yaml was preserved. Click Reload YASB to load changes."
                }
                exit 0
            }
        } catch {}
    }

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
    if (-not $downloadUrl -and $Channel -eq 'main') {
        if ($Revision -match '^[a-f0-9]{40}$') {
            $commitRef = $Revision
            $downloadUrl = "https://github.com/$Repo/archive/$commitRef.zip"
            $sourceLabel = "Development ($($commitRef.Substring(0,7)))"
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
        Expand-Archive -LiteralPath $zipFile -DestinationPath $extDir -Force
        $payloadRoot = $extDir
        if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'manifest.json'))) {
            $sub = @(Get-ChildItem -LiteralPath $extDir -Directory | Select-Object -First 1)
            if ($sub.Count -gt 0 -and (Test-Path -LiteralPath (Join-Path $sub[0].FullName 'manifest.json'))) {
                $payloadRoot = $sub[0].FullName
            }
        }
        if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'layouts\neobrutal.qml'))) {
            throw 'Downloaded archive does not contain a valid Yasbrutalist shell.'
        }
        $newManifest = Get-Content -LiteralPath (Join-Path $payloadRoot 'manifest.json') -Raw | ConvertFrom-Json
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
